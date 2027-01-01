"! What the tools have in common: one local class per tool, named after its SOURCE in ZAIB_TOOL.
"! The limits are in ZCL_AIB_USER_ADMIN_RULES.
CLASS lcl_tool DEFINITION INHERITING FROM zcl_aib_tool ABSTRACT.
  PUBLIC SECTION.
    METHODS constructor
      IMPORTING api TYPE REF TO zif_aib_user_admin_api.
  PROTECTED SECTION.
    DATA api TYPE REF TO zif_aib_user_admin_api.
    DATA rules TYPE REF TO zcl_aib_user_admin_rules.
ENDCLASS.
CLASS lcl_tool IMPLEMENTATION.
  METHOD constructor.
    super->constructor( ).
    me->api = api.
    me->rules = NEW #( api ).
  ENDMETHOD.
ENDCLASS.

"! SOURCE = CREATE_ROLE
"! Creates a role for users of the AI Bridge
CLASS lcl_create_role DEFINITION INHERITING FROM lcl_tool FINAL.
  PROTECTED SECTION.
    METHODS define REDEFINITION.
    METHODS run REDEFINITION.
  PRIVATE SECTION.
    DATA:
      input TYPE zcl_aib_user_admin_rules=>ty_role_input,
      BEGIN OF output,
        role    TYPE string,
        created TYPE abap_bool,
      END OF output.
ENDCLASS.
CLASS lcl_create_role IMPLEMENTATION.
  METHOD define.
    DATA(authorizations) =
      `Leave it out for a role that may only call the server and sees no tool. ` &&
      `Tools need object ZAIB_TOOL with ZAIB_TSET (toolset), ZAIB_TNAM (tool name in upper case) and ACTVT 03. ` &&
      `Processes need object ZAIB_PROC with ZAIB_PNAM (process name) and ACTVT 16. ` &&
      `The maintenance app needs ACTVT 02 of ZAIB_TOOL (toolset), ZAIB_ACC (access point) or ZAIB_CONN (connection), ` &&
      `locks need ZAIB_LOCK with 03 display, 05 lock, 95 unlock. Only full names.`.
    result = VALUE #(
      activity = zif_aib_tool=>activity_create
      input    = REF #( input )
      output   = REF #( output )
      fields   = VALUE #(
        ( name = `INPUT-NAME`           text = `Name of the new role in upper case, starts with ZAIB_GEN_` min_length = 10 )
        ( name = `INPUT-DESCRIPTION`    text = `Short text of the role` )
        ( name = `INPUT-AUTHORIZATIONS` text = authorizations optional = abap_true max_entries = 20 )
        ( name = `INPUT-AUTHORIZATIONS-OBJECT` text = `Authorization object, starts with ZAIB_` )
        ( name = `INPUT-AUTHORIZATIONS-FIELDS` text = `All fields of the object` min_entries = 1 max_entries = 10 )
        ( name = `INPUT-AUTHORIZATIONS-FIELDS-FIELD`  text = `Field of the object` )
        ( name = `INPUT-AUTHORIZATIONS-FIELDS-VALUES` text = `Single values, no wildcards`
          min_entries = 1 max_entries = 50 ) ) ).
  ENDMETHOD.

  METHOD run.
    DATA(role) = rules->read_role( input ).
    api->create_role( role ).
    output-role = role-name.
    output-created = abap_true.
  ENDMETHOD.
ENDCLASS.

"! SOURCE = CREATE_USER
"! Creates a user, on request with a password. The password is never an input, because the audit stores the input.
"! It is only in the answer, so the client and its model see it once. The audit does not store answers.
"! The SAP functions behind it commit on their own. The audit entry is committed before.
CLASS lcl_create_user DEFINITION INHERITING FROM lcl_tool FINAL.
  PROTECTED SECTION.
    METHODS define REDEFINITION.
    METHODS run REDEFINITION.
  PRIVATE SECTION.
    DATA:
      input TYPE zcl_aib_user_admin_rules=>ty_user_input,
      BEGIN OF output,
        user      TYPE string,
        created   TYPE abap_bool,
        valid_to  TYPE string,
        password  TYPE string,
        next_step TYPE string,
      END OF output.
ENDCLASS.
CLASS lcl_create_user IMPLEMENTATION.
  METHOD define.
    DATA(password_type) =
      `none (default): no logon with a password. initial: generated, must be changed at the first logon. ` &&
      `productive: generated, works at once, for automatic tests. The answer shows it once.`.
    DATA(days) = |{ zcl_aib_user_admin_rules=>default_days }|.
    result = VALUE #(
      activity = zif_aib_tool=>activity_create
      input    = REF #( input )
      output   = REF #( output )
      fields   = VALUE #(
        ( name = `INPUT-NAME`      text = `Name of the new user in upper case, starts with ZAIB_` min_length = 6 )
        ( name = `INPUT-LAST_NAME` text = `Last name` )
        ( name = `INPUT-ROLES`     text = `Existing roles, start with ZAIB_GEN_` min_entries = 1 max_entries = 10 )
        ( name = `INPUT-USER_TYPE` text = `dialog (default) for people, system for tests and technical access`
          optional = abap_true allowed = VALUE #( ( `dialog` ) ( `system` ) ) )
        ( name = `INPUT-VALID_DAYS` text = |1 to { zcl_aib_user_admin_rules=>max_days }, default { days }| default = days )
        ( name = `INPUT-PASSWORD_TYPE` text = password_type
          optional = abap_true allowed = VALUE #( ( `none` ) ( `initial` ) ( `productive` ) ) )
        " Only in the answer if the system has generated one
        ( name = `OUTPUT-PASSWORD` optional = abap_true ) ) ).
  ENDMETHOD.

  METHOD run.
    DATA(user) = rules->read_user( input = input today = cl_abap_context_info=>get_system_date( ) ).
    output-password = api->create_user( user ).
    output-user = user-name.
    output-created = abap_true.
    output-valid_to = |{ user-valid_to DATE = ISO }|.
    output-next_step = SWITCH #( user-password_type
      WHEN zif_aib_user_admin_api=>password_type-initial
      THEN `Store the password safely, it is not shown again. The user must change it at the first logon.`
      WHEN zif_aib_user_admin_api=>password_type-productive
      THEN `Store the password safely, it is not shown again.`
      ELSE `The user has no password. An administrator sets it in transaction SU01.` ).
  ENDMETHOD.
ENDCLASS.

"! SOURCE = ASSIGN_ROLE
"! Adds one role to an existing user, the other roles stay. The SAP function commits on its own.
CLASS lcl_assign_role DEFINITION INHERITING FROM lcl_tool FINAL.
  PROTECTED SECTION.
    METHODS define REDEFINITION.
    METHODS run REDEFINITION.
  PRIVATE SECTION.
    DATA:
      input TYPE zcl_aib_user_admin_rules=>ty_assignment_input,
      BEGIN OF output,
        user     TYPE string,
        role     TYPE string,
        assigned TYPE abap_bool,
        valid_to TYPE string,
      END OF output.
ENDCLASS.
CLASS lcl_assign_role IMPLEMENTATION.
  METHOD define.
    DATA(days) = |{ zcl_aib_user_admin_rules=>default_days }|.
    result = VALUE #(
      activity = zif_aib_tool=>activity_create
      input    = REF #( input )
      output   = REF #( output )
      fields   = VALUE #(
        ( name = `INPUT-USER` text = `Existing user in upper case, starts with ZAIB_` min_length = 6 )
        ( name = `INPUT-ROLE` text = `Existing role in upper case, starts with ZAIB_GEN_` min_length = 10 )
        ( name = `INPUT-VALID_DAYS`
          text = |1 to { zcl_aib_user_admin_rules=>max_days }, default { days }, never longer than the user|
          default = days ) ) ).
  ENDMETHOD.

  METHOD run.
    DATA(assignment) = rules->read_assignment( input  = input
                                               today  = cl_abap_context_info=>get_system_date( )
                                               caller = |{ sy-uname }| ).
    api->assign_role( assignment ).
    output-user = assignment-user.
    output-role = assignment-role.
    output-assigned = abap_true.
    output-valid_to = |{ assignment-valid_to DATE = ISO }|.
  ENDMETHOD.
ENDCLASS.

"! SOURCE = DELETE_ROLE
"! Deletes one role ZAIB_GEN_*
CLASS lcl_delete_role DEFINITION INHERITING FROM lcl_tool FINAL.
  PROTECTED SECTION.
    METHODS define REDEFINITION.
    METHODS run REDEFINITION.
  PRIVATE SECTION.
    DATA:
      BEGIN OF input,
        name TYPE c LENGTH 30,
      END OF input,
      BEGIN OF output,
        role    TYPE string,
        deleted TYPE abap_bool,
      END OF output.
ENDCLASS.
CLASS lcl_delete_role IMPLEMENTATION.
  METHOD define.
    result = VALUE #(
      activity = zif_aib_tool=>activity_delete
      input    = REF #( input )
      output   = REF #( output )
      fields   = VALUE #(
        ( name = `INPUT-NAME` text = `Full name of the role in upper case, starts with ZAIB_GEN_, no wildcards`
          min_length = 10 ) ) ).
  ENDMETHOD.

  METHOD run.
    rules->check_role_to_delete( |{ input-name }| ).
    api->delete_role( |{ input-name }| ).
    output-role = input-name.
    output-deleted = abap_true.
  ENDMETHOD.
ENDCLASS.

"! SOURCE = DELETE_USER
"! Deletes one user ZAIB_*
CLASS lcl_delete_user DEFINITION INHERITING FROM lcl_tool FINAL.
  PROTECTED SECTION.
    METHODS define REDEFINITION.
    METHODS run REDEFINITION.
  PRIVATE SECTION.
    DATA:
      BEGIN OF input,
        name TYPE c LENGTH 12,
      END OF input,
      BEGIN OF output,
        user    TYPE string,
        deleted TYPE abap_bool,
      END OF output.
ENDCLASS.
CLASS lcl_delete_user IMPLEMENTATION.
  METHOD define.
    result = VALUE #(
      activity = zif_aib_tool=>activity_delete
      input    = REF #( input )
      output   = REF #( output )
      fields   = VALUE #(
        ( name = `INPUT-NAME` text = `Full name of the user in upper case, starts with ZAIB_, no wildcards`
          min_length = 6 ) ) ).
  ENDMETHOD.

  METHOD run.
    rules->check_user_to_delete( name = |{ input-name }| caller = |{ sy-uname }| ).
    api->delete_user( |{ input-name }| ).
    output-user = input-name.
    output-deleted = abap_true.
  ENDMETHOD.
ENDCLASS.
