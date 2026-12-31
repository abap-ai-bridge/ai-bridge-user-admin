"! Limits of the admin tools. They are code on purpose: no configuration and no authorization widens them.
"! <ul><li>only users ZAIB_* and roles ZAIB_GEN_*. Existing roles are never changed, only deleted.
"! Existing users can get one more role, nothing else in them changes</li>
"! <li>nobody assigns a role to the own user</li>
"! <li>deleting needs exactly one full name, never the caller and never a role that still has users</li>
"! <li>only authorization objects ZAIB_*, only activity 03, no wildcards, never the toolset USER_ADMIN</li>
"! <li>exceptions with full names only: ZAIB_PROC (run a process) has only activity 16, the maintenance app
"! has 02 for ZAIB_ACC, ZAIB_CONN and ZAIB_TOOL and 03, 05, 95 for ZAIB_LOCK, never for USER_ADMIN*</li>
"! <li>users and added roles end after 90 days at the latest</li>
"! <li>never in a productive client</li></ul>
CLASS zcl_aib_user_admin_rules DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    CONSTANTS user_prefix TYPE string VALUE `ZAIB_`.
    CONSTANTS role_prefix TYPE string VALUE `ZAIB_GEN_`.
    CONSTANTS object_prefix TYPE string VALUE `ZAIB_`.
    CONSTANTS process_object TYPE string VALUE `ZAIB_PROC`.
    CONSTANTS access_object TYPE string VALUE `ZAIB_ACC`.
    CONSTANTS connection_object TYPE string VALUE `ZAIB_CONN`.
    CONSTANTS lock_object TYPE string VALUE `ZAIB_LOCK`.
    CONSTANTS tool_object TYPE string VALUE `ZAIB_TOOL`.
    CONSTANTS toolset TYPE string VALUE `USER_ADMIN`.
    CONSTANTS max_days TYPE i VALUE 90.
    CONSTANTS default_days TYPE i VALUE 30.
    METHODS constructor
      IMPORTING api TYPE REF TO zif_aib_user_admin_api.
    "! @parameter args_json | already checked against the input schema
    METHODS read_role
      IMPORTING args_json     TYPE string
      RETURNING VALUE(result) TYPE zif_aib_user_admin_api=>ty_role
      RAISING   zcx_aib_tool.
    "! @parameter args_json | already checked against the input schema
    METHODS read_user
      IMPORTING args_json     TYPE string
                today         TYPE d
      RETURNING VALUE(result) TYPE zif_aib_user_admin_api=>ty_user
      RAISING   zcx_aib_tool.
    "! One more role for an existing user
    "! @parameter args_json | already checked against the input schema
    METHODS read_assignment
      IMPORTING args_json     TYPE string
                today         TYPE d
                caller        TYPE string
      RETURNING VALUE(result) TYPE zif_aib_user_admin_api=>ty_new_assignment
      RAISING   zcx_aib_tool.
    "! Name of the role to delete
    METHODS read_role_to_delete
      IMPORTING args_json     TYPE string
      RETURNING VALUE(result) TYPE string
      RAISING   zcx_aib_tool.
    "! Name of the user to delete
    METHODS read_user_to_delete
      IMPORTING args_json     TYPE string
                caller        TYPE string
      RETURNING VALUE(result) TYPE string
      RAISING   zcx_aib_tool.
  PRIVATE SECTION.
    CONSTANTS name_chars TYPE string VALUE `ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_`.
    DATA api TYPE REF TO zif_aib_user_admin_api.
    METHODS parse
      IMPORTING args_json     TYPE string
      RETURNING VALUE(result) TYPE REF TO zcl_aib_json
      RAISING   zcx_aib_tool.
    METHODS check_client
      RAISING zcx_aib_tool.
    METHODS check_name
      IMPORTING name       TYPE string
                prefix     TYPE string
                max_length TYPE i
      RAISING   zcx_aib_tool.
    METHODS read_authorization
      IMPORTING args          TYPE REF TO zcl_aib_json
                id            TYPE i
                auth_no       TYPE i
      RETURNING VALUE(result) TYPE zif_aib_user_admin_api=>tt_value
      RAISING   zcx_aib_tool.
    "! Activities a role may get for this object
    METHODS allowed_activities
      IMPORTING object        TYPE string
      RETURNING VALUE(result) TYPE zif_aib_user_admin_api=>tt_field.
    METHODS check_value
      IMPORTING object TYPE string
                field  TYPE string
                value  TYPE string
      RAISING   zcx_aib_tool.
    METHODS read_days
      IMPORTING args          TYPE REF TO zcl_aib_json
      RETURNING VALUE(result) TYPE i
      RAISING   zcx_aib_tool.
    "! Every role may start the HTTP service of the MCP server, nothing else
    METHODS start_authorization
      RETURNING VALUE(result) TYPE zif_aib_user_admin_api=>tt_value.
ENDCLASS.
CLASS zcl_aib_user_admin_rules IMPLEMENTATION.
  METHOD constructor.
    me->api = api.
  ENDMETHOD.

  METHOD read_role.
    check_client( ).
    DATA(args) = parse( args_json ).
    DATA(name) = args->child( name = `name` )-value.
    check_name( name = name prefix = role_prefix max_length = 30 ).
    IF api->role_exists( name ) = abap_true.
      RAISE EXCEPTION NEW zcx_aib_tool( message = |Role { name } exists. This tool only creates new roles.| ).
    ENDIF.
    result-name = name.
    result-description = args->child( name = `description` )-value.
    result-values = start_authorization( ).
    DATA(auth_no) = 1.
    DATA(list) = args->child( name = `authorizations` ).
    IF list-id <> 0.
      LOOP AT args->children( list-id ) INTO DATA(entry).
        auth_no = auth_no + 1.
        APPEND LINES OF read_authorization( args = args id = entry-id auth_no = auth_no ) TO result-values.
      ENDLOOP.
    ENDIF.
  ENDMETHOD.

  METHOD read_user.
    check_client( ).
    DATA(args) = parse( args_json ).
    DATA(name) = args->child( name = `name` )-value.
    check_name( name = name prefix = user_prefix max_length = 12 ).
    IF api->user_exists( name ) = abap_true.
      RAISE EXCEPTION NEW zcx_aib_tool( message = |User { name } exists. This tool only creates new users.| ).
    ENDIF.
    result-name = name.
    result-last_name = args->child( name = `lastName` )-value.
    result-type = COND #( WHEN args->child( name = `userType` )-value = `system` THEN 'B' ELSE 'A' ).
    result-valid_to = today + read_days( args ).

    LOOP AT args->children( args->child( name = `roles` )-id ) INTO DATA(role).
      check_name( name = role-value prefix = role_prefix max_length = 30 ).
      IF api->role_exists( role-value ) = abap_false.
        RAISE EXCEPTION NEW zcx_aib_tool( message = |Role { role-value } does not exist.| ).
      ENDIF.
      APPEND role-value TO result-roles.
    ENDLOOP.
  ENDMETHOD.

  METHOD read_assignment.
    check_client( ).
    DATA(args) = parse( args_json ).
    DATA(user) = args->child( name = `user` )-value.
    DATA(role) = args->child( name = `role` )-value.
    check_name( name = user prefix = user_prefix max_length = 12 ).
    check_name( name = role prefix = role_prefix max_length = 30 ).
    IF user = caller.
      RAISE EXCEPTION NEW zcx_aib_tool( message = `You cannot assign a role to your own user.` ).
    ENDIF.
    IF api->user_exists( user ) = abap_false.
      RAISE EXCEPTION NEW zcx_aib_tool( message = |User { user } does not exist.| ).
    ENDIF.
    IF api->role_exists( role ) = abap_false.
      RAISE EXCEPTION NEW zcx_aib_tool( message = |Role { role } does not exist.| ).
    ENDIF.
    LOOP AT api->get_assignments( user ) INTO DATA(existing).
      " The SAP function takes the complete list of direct roles, so indirect ones would not be safe
      IF existing-indirect = abap_true.
        RAISE EXCEPTION NEW zcx_aib_tool(
          message = |User { user } has roles from a composite role or from HR. Assign the role in SU01.| ).
      ENDIF.
      IF existing-role = role AND existing-valid_to >= today.
        RAISE EXCEPTION NEW zcx_aib_tool( message = |User { user } already has role { role }.| ).
      ENDIF.
    ENDLOOP.
    result-user = user.
    result-role = role.
    result-valid_to = today + read_days( args ).
    DATA(user_end) = api->get_user_end( user ).
    IF user_end IS NOT INITIAL AND user_end < today.
      RAISE EXCEPTION NEW zcx_aib_tool( message = |User { user } is not valid any more.| ).
    ENDIF.
    IF user_end IS NOT INITIAL AND user_end < result-valid_to.
      result-valid_to = user_end.
    ENDIF.
  ENDMETHOD.

  METHOD read_days.
    result = default_days.
    DATA(node) = args->child( name = `validDays` ).
    IF node-id = 0.
      RETURN.
    ENDIF.
    " The length protects the conversion
    IF strlen( node-value ) > 3 OR node-value CN `0123456789`.
      RAISE EXCEPTION NEW zcx_aib_tool( message = |validDays: a number from 1 to { max_days }.| ).
    ENDIF.
    result = node-value.
    IF result < 1 OR result > max_days.
      RAISE EXCEPTION NEW zcx_aib_tool( message = |validDays: a number from 1 to { max_days }.| ).
    ENDIF.
  ENDMETHOD.

  METHOD read_role_to_delete.
    check_client( ).
    result = parse( args_json )->child( name = `name` )-value.
    check_name( name = result prefix = role_prefix max_length = 30 ).
    IF api->role_exists( result ) = abap_false.
      RAISE EXCEPTION NEW zcx_aib_tool( message = |Role { result } does not exist.| ).
    ENDIF.
    DATA(users) = api->get_role_users( result ).
    IF users IS NOT INITIAL.
      RAISE EXCEPTION NEW zcx_aib_tool(
        message = |Role { result } still has { lines( users ) } user(s), first { users[ 1 ] }. Nothing deleted.| ).
    ENDIF.
  ENDMETHOD.

  METHOD read_user_to_delete.
    check_client( ).
    result = parse( args_json )->child( name = `name` )-value.
    check_name( name = result prefix = user_prefix max_length = 12 ).
    IF result = caller.
      RAISE EXCEPTION NEW zcx_aib_tool( message = `You cannot delete your own user.` ).
    ENDIF.
    IF api->user_exists( result ) = abap_false.
      RAISE EXCEPTION NEW zcx_aib_tool( message = |User { result } does not exist.| ).
    ENDIF.
  ENDMETHOD.

  METHOD parse.
    TRY.
        result = zcl_aib_json=>parse_string( args_json ).
      CATCH zcx_aib_json INTO DATA(error).
        RAISE EXCEPTION NEW zcx_aib_tool( message = `The input is not a valid JSON object.` previous = error ).
    ENDTRY.
  ENDMETHOD.

  METHOD check_client.
    IF api->is_productive( ) = abap_true.
      RAISE EXCEPTION NEW zcx_aib_tool( message = `Not available in a productive client.` ).
    ENDIF.
  ENDMETHOD.

  METHOD check_name.
    DATA(prefix_length) = strlen( prefix ).
    IF strlen( name ) <= prefix_length OR strlen( name ) > max_length OR name CN name_chars.
      DATA(is_valid) = abap_false.
    ELSE.
      is_valid = xsdbool( substring( val = name len = prefix_length ) = prefix ).
    ENDIF.
    IF is_valid = abap_false.
      RAISE EXCEPTION NEW zcx_aib_tool(
        message = |{ name }: the name must start with { prefix }, have at most { max_length } characters |
               && |and contain only A-Z, 0-9 and _.| ).
    ENDIF.
  ENDMETHOD.

  METHOD read_authorization.
    DATA seen TYPE zif_aib_user_admin_api=>tt_field.
    DATA(object) = args->child( parent_id = id name = `object` )-value.
    check_name( name = object prefix = object_prefix max_length = 10 ).
    DATA(fields) = api->get_fields( object ).
    IF fields IS INITIAL.
      RAISE EXCEPTION NEW zcx_aib_tool( message = |Authorization object { object } does not exist.| ).
    ENDIF.
    LOOP AT args->children( args->child( parent_id = id name = `fields` )-id ) INTO DATA(entry).
      DATA(field) = args->child( parent_id = entry-id name = `field` )-value.
      IF NOT line_exists( fields[ table_line = field ] ).
        RAISE EXCEPTION NEW zcx_aib_tool( message = |{ object } has no field { field }. Fields: | &&
          concat_lines_of( table = fields sep = `, ` ) ).
      ENDIF.
      IF line_exists( seen[ table_line = field ] ).
        RAISE EXCEPTION NEW zcx_aib_tool( message = |{ object }: field { field } occurs twice.| ).
      ENDIF.
      APPEND field TO seen.
      LOOP AT args->children( args->child( parent_id = entry-id name = `values` )-id ) INTO DATA(value).
        check_value( object = object field = field value = value-value ).
        APPEND VALUE #( auth_no = auth_no object = object field = field value = value-value ) TO result.
      ENDLOOP.
    ENDLOOP.
    " A field without a value would be open in PFCG
    LOOP AT fields INTO field.
      IF NOT line_exists( seen[ table_line = field ] ).
        RAISE EXCEPTION NEW zcx_aib_tool( message = |{ object }: field { field } is missing.| ).
      ENDIF.
    ENDLOOP.
  ENDMETHOD.

  METHOD check_value.
    IF value CA `*` OR value <> to_upper( value ) OR value <> condense( value ).
      RAISE EXCEPTION NEW zcx_aib_tool(
        message = |{ field }: only single values in upper case, no * and no spaces around them.| ).
    ENDIF.
    IF field = `ACTVT`.
      DATA(activities) = allowed_activities( object ).
      IF NOT line_exists( activities[ table_line = value ] ).
        RAISE EXCEPTION NEW zcx_aib_tool( message = |ACTVT: only { concat_lines_of( table = activities sep = `, ` ) } | &&
          |is allowed for { object }.| ).
      ENDIF.
      RETURN.
    ENDIF.
    IF ( object = process_object OR object = access_object OR object = connection_object OR object = lock_object )
        AND value CN name_chars.
      RAISE EXCEPTION NEW zcx_aib_tool( message = |{ field }: full names only, with A-Z, 0-9 and _.| ).
    ENDIF.
    " The access point, the toolset and the tools have this name or start with it
    IF ( field = `ZAIB_TSET` OR field = `ZAIB_ANAM` OR field = `ZAIB_LNAM` )
        AND strlen( value ) >= strlen( toolset ) AND substring( val = value len = strlen( toolset ) ) = toolset.
      RAISE EXCEPTION NEW zcx_aib_tool( message = |{ field }: { value } cannot be granted by a tool.| ).
    ENDIF.
  ENDMETHOD.

  METHOD allowed_activities.
    CASE object.
      WHEN process_object.
        result = VALUE #( ( `16` ) ).
      WHEN access_object OR connection_object.
        result = VALUE #( ( `02` ) ).
      WHEN lock_object.
        result = VALUE #( ( `03` ) ( `05` ) ( `95` ) ).
      WHEN tool_object.
        result = VALUE #( ( `03` ) ( `02` ) ).
      WHEN OTHERS.
        result = VALUE #( ( `03` ) ).
    ENDCASE.
  ENDMETHOD.

  METHOD start_authorization.
    result = VALUE #( auth_no = 1 object = 'S_START'
      ( field = 'AUTHPGMID' value = 'R3TR' )
      ( field = 'AUTHOBJTYP' value = 'HTTP' )
      ( field = 'AUTHOBJNAM' value = 'ZAIB_MCP' ) ).
  ENDMETHOD.
ENDCLASS.
