"! Tests of the limits and of both tools with a double for the SAP system. Creates nothing.
CLASS zcl_aib_user_admin_test DEFINITION PUBLIC FINAL CREATE PUBLIC FOR TESTING RISK LEVEL HARMLESS DURATION SHORT.
  PUBLIC SECTION.
    INTERFACES zif_aib_user_admin_api.
  PRIVATE SECTION.
    DATA productive TYPE abap_bool.
    DATA roles TYPE zif_aib_user_admin_api=>tt_role_name.
    DATA users TYPE zif_aib_user_admin_api=>tt_role_name.
    DATA new_role TYPE zif_aib_user_admin_api=>ty_role.
    DATA new_user TYPE zif_aib_user_admin_api=>ty_user.
    DATA role_users TYPE zif_aib_user_admin_api=>tt_role_name.
    DATA deleted TYPE string.
    DATA user_end TYPE d.
    DATA assignments TYPE zif_aib_user_admin_api=>tt_assignment.
    DATA new_assignment TYPE zif_aib_user_admin_api=>ty_new_assignment.
    METHODS setup.
    "! Same way as the factory creates it
    METHODS new_tool
      IMPORTING source        TYPE zaib_tool-source
      RETURNING VALUE(result) TYPE REF TO zif_aib_tool.
    "! Same order as in the call chain: input schema first, then the tool
    METHODS run
      IMPORTING tool          TYPE REF TO zif_aib_tool
                args          TYPE string
      RETURNING VALUE(result) TYPE string.
    METHODS role_with
      IMPORTING authorizations TYPE string
      RETURNING VALUE(result)  TYPE string.
    METHODS create_user
      IMPORTING args          TYPE string
      RETURNING VALUE(result) TYPE string.
    METHODS assert_role_rejected
      IMPORTING authorizations TYPE string
                text           TYPE string.
    METHODS assign_role
      IMPORTING args          TYPE string
      RETURNING VALUE(result) TYPE string.
    METHODS assert_assignment_rejected
      IMPORTING args TYPE string
                text TYPE string.
    METHODS role_for_demo FOR TESTING.
    METHODS role_without_tools FOR TESTING.
    METHODS role_names FOR TESTING.
    METHODS no_other_objects FOR TESTING.
    METHODS display_only FOR TESTING.
    METHODS role_for_process FOR TESTING.
    METHODS process_limits FOR TESTING.
    METHODS role_for_maintenance FOR TESTING.
    METHODS maintenance_limits FOR TESTING.
    METHODS no_wildcards FOR TESTING.
    METHODS admin_cannot_be_granted FOR TESTING.
    METHODS fields_must_be_complete FOR TESTING.
    METHODS user_with_role FOR TESTING.
    METHODS user_names FOR TESTING.
    METHODS user_needs_generated_role FOR TESTING.
    METHODS validity_is_limited FOR TESTING.
    METHODS no_password_input FOR TESTING.
    METHODS no_password_by_default FOR TESTING.
    METHODS generated_password FOR TESTING.
    METHODS never_in_production FOR TESTING.
    METHODS assigns_one_role FOR TESTING.
    METHODS assign_needs_exact_names FOR TESTING.
    METHODS assign_not_twice FOR TESTING.
    METHODS assign_not_with_indirect_roles FOR TESTING.
    METHODS assign_not_to_own_user FOR TESTING.
    METHODS assignment_ends_with_user FOR TESTING.
    METHODS assignment_validity FOR TESTING.
    METHODS no_assignment_in_production FOR TESTING.
    METHODS deletes_one_user FOR TESTING.
    METHODS deletes_one_role FOR TESTING.
    METHODS delete_needs_exact_name FOR TESTING.
    METHODS keeps_own_user FOR TESTING.
    METHODS keeps_role_with_users FOR TESTING.
    METHODS no_delete_in_production FOR TESTING.
    METHODS delete_is_own_activity FOR TESTING RAISING cx_static_check.
    METHODS unknown_source FOR TESTING.
ENDCLASS.
CLASS zcl_aib_user_admin_test IMPLEMENTATION.
  METHOD zif_aib_user_admin_api~is_productive.
    result = productive.
  ENDMETHOD.
  METHOD zif_aib_user_admin_api~get_fields.
    CASE object.
      WHEN `ZAIB_TOOL`.
        result = VALUE #( ( `ZAIB_TSET` ) ( `ZAIB_TNAM` ) ( `ACTVT` ) ).
      WHEN `ZAIB_DEMO`.
        result = VALUE #( ( `ZAIB_VKORG` ) ( `ACTVT` ) ).
      WHEN `ZAIB_PROC`.
        result = VALUE #( ( `ACTVT` ) ( `ZAIB_PNAM` ) ).
      WHEN `ZAIB_ACC`.
        result = VALUE #( ( `ACTVT` ) ( `ZAIB_ANAM` ) ).
      WHEN `ZAIB_CONN`.
        result = VALUE #( ( `ACTVT` ) ( `ZAIB_CNAM` ) ).
      WHEN `ZAIB_LOCK`.
        result = VALUE #( ( `ACTVT` ) ( `ZAIB_LKIN` ) ( `ZAIB_LNAM` ) ).
    ENDCASE.
  ENDMETHOD.
  METHOD zif_aib_user_admin_api~role_exists.
    result = xsdbool( line_exists( roles[ table_line = name ] ) ).
  ENDMETHOD.
  METHOD zif_aib_user_admin_api~user_exists.
    result = xsdbool( line_exists( users[ table_line = name ] ) ).
  ENDMETHOD.
  METHOD zif_aib_user_admin_api~create_role.
    new_role = role.
  ENDMETHOD.
  METHOD zif_aib_user_admin_api~create_user.
    new_user = user.
    IF user-password_type <> zif_aib_user_admin_api=>password_type-none.
      password = 'Se"cret1'.
    ENDIF.
  ENDMETHOD.

  METHOD zif_aib_user_admin_api~get_user_end.
    result = user_end.
  ENDMETHOD.
  METHOD zif_aib_user_admin_api~get_assignments.
    result = assignments.
  ENDMETHOD.
  METHOD zif_aib_user_admin_api~assign_role.
    new_assignment = assignment.
  ENDMETHOD.
  METHOD zif_aib_user_admin_api~get_role_users.
    result = role_users.
  ENDMETHOD.
  METHOD zif_aib_user_admin_api~delete_role.
    deleted = deleted && |role { name };|.
  ENDMETHOD.
  METHOD zif_aib_user_admin_api~delete_user.
    deleted = deleted && |user { name };|.
  ENDMETHOD.

  METHOD setup.
    roles = VALUE #( ( `ZAIB_GEN_OLD` ) ( `SAP_ALL_ROLE` ) ).
    users = VALUE #( ( `ZAIB_OLD` ) ).
  ENDMETHOD.
  METHOD new_tool.
    DATA config TYPE REF TO zif_aib_tool_config.
    DATA(handler) = NEW zcl_aib_user_admin_tools( me ).
    config = handler.
    config->configure( tool = 'test' source = source ).
    result = handler.
  ENDMETHOD.
  METHOD run.
    TRY.
        NEW zcl_aib_schema( )->check( schema_json = tool->get_definition( )-input_schema args_json = args ).
        result = tool->execute( VALUE #( args_json = args ) )-json.
      CATCH zcx_aib_tool INTO DATA(error).
        result = |ERROR { error->get_text( ) }|.
    ENDTRY.
  ENDMETHOD.
  METHOD role_with.
    result = run( tool = new_tool( zcl_aib_user_admin_tools=>source_of-create_role )
                  args = `{"name":"ZAIB_GEN_X","description":"Test","authorizations":[` && authorizations && `]}` ).
  ENDMETHOD.
  METHOD create_user.
    result = run( tool = new_tool( zcl_aib_user_admin_tools=>source_of-create_user ) args = args ).
  ENDMETHOD.
  METHOD assert_role_rejected.
    DATA(answer) = role_with( authorizations ).
    cl_abap_unit_assert=>assert_true( act = xsdbool( answer CP |ERROR *{ text }*| ) msg = answer ).
    cl_abap_unit_assert=>assert_initial( new_role ).
  ENDMETHOD.

  METHOD assign_role.
    result = run( tool = new_tool( zcl_aib_user_admin_tools=>source_of-assign_role ) args = args ).
  ENDMETHOD.
  METHOD assert_assignment_rejected.
    DATA(answer) = assign_role( args ).
    cl_abap_unit_assert=>assert_true( act = xsdbool( answer CP |ERROR *{ text }*| ) msg = |{ args }: { answer }| ).
    cl_abap_unit_assert=>assert_initial( new_assignment ).
  ENDMETHOD.

  METHOD role_for_demo.
    cl_abap_unit_assert=>assert_equals(
      act = role_with( `{"object":"ZAIB_DEMO","fields":[{"field":"ZAIB_VKORG","values":["2000","3000"]},` &&
                       `{"field":"ACTVT","values":["03"]}]}` )
      exp = `{"role":"ZAIB_GEN_X","created":true}` ).
    " Three values for the start of the service, three from the input
    cl_abap_unit_assert=>assert_equals( act = lines( new_role-values ) exp = 6 ).
    cl_abap_unit_assert=>assert_equals( act = new_role-values[ 5 ]-value exp = '3000' ).
    cl_abap_unit_assert=>assert_equals( act = new_role-values[ 5 ]-auth_no exp = 2 ).
  ENDMETHOD.
  METHOD role_without_tools.
    run( tool = new_tool( zcl_aib_user_admin_tools=>source_of-create_role ) args = `{"name":"ZAIB_GEN_B","description":"Test"}` ).
    cl_abap_unit_assert=>assert_equals( act = lines( new_role-values ) exp = 3 ).
    cl_abap_unit_assert=>assert_equals( act = new_role-values[ 3 ]-value exp = 'ZAIB_MCP' ).
  ENDMETHOD.
  METHOD role_names.
    LOOP AT VALUE string_table( ( `Z_OTHER_ROLE` ) ( `ZAIB_GEN_` && `*` ) ( `ZAIB_GEN_a` ) ( `ZAIB_GEN_OLD` ) ) INTO DATA(name).
      DATA(answer) = run( tool = new_tool( zcl_aib_user_admin_tools=>source_of-create_role )
                          args = `{"name":"` && name && `","description":"Test"}` ).
      cl_abap_unit_assert=>assert_true( act = xsdbool( answer CP `ERROR *` ) msg = name ).
    ENDLOOP.
    cl_abap_unit_assert=>assert_initial( new_role ).
  ENDMETHOD.
  METHOD no_other_objects.
    assert_role_rejected( authorizations = `{"object":"S_DEVELOP","fields":[{"field":"ACTVT","values":["03"]}]}`
                          text = `must start with ZAIB_` ).
    assert_role_rejected( authorizations = `{"object":"ZAIB_NONE","fields":[{"field":"ACTVT","values":["03"]}]}`
                          text = `does not exist` ).
  ENDMETHOD.
  METHOD display_only.
    assert_role_rejected( authorizations = `{"object":"ZAIB_DEMO","fields":[{"field":"ZAIB_VKORG","values":["2000"]},` &&
                                           `{"field":"ACTVT","values":["03","01"]}]}`
                          text = `only 03` ).
  ENDMETHOD.
  METHOD role_for_process.
    cl_abap_unit_assert=>assert_equals(
      act = role_with( `{"object":"ZAIB_PROC","fields":[{"field":"ZAIB_PNAM","values":["DEMO_AGENT"]},` &&
                       `{"field":"ACTVT","values":["16"]}]}` )
      exp = `{"role":"ZAIB_GEN_X","created":true}` ).
    cl_abap_unit_assert=>assert_equals( act = lines( new_role-values ) exp = 5 ).
    cl_abap_unit_assert=>assert_equals( act = new_role-values[ 4 ]-value exp = 'DEMO_AGENT' ).
    cl_abap_unit_assert=>assert_equals( act = new_role-values[ 5 ]-value exp = '16' ).
  ENDMETHOD.
  METHOD process_limits.
    " 16 only for ZAIB_PROC
    assert_role_rejected( authorizations = `{"object":"ZAIB_DEMO","fields":[{"field":"ZAIB_VKORG","values":["2000"]},` &&
                                           `{"field":"ACTVT","values":["16"]}]}`
                          text = `only 03` ).
    " and nothing else there
    LOOP AT VALUE string_table( ( `01` ) ( `02` ) ( `03` ) ( `06` ) ) INTO DATA(activity).
      assert_role_rejected( authorizations = `{"object":"ZAIB_PROC","fields":[{"field":"ZAIB_PNAM","values":["DEMO_AGENT"]},` &&
                                             `{"field":"ACTVT","values":["16","` && activity && `"]}]}`
                            text = `only 16` ).
    ENDLOOP.
    LOOP AT VALUE string_table( ( `*` ) ( `DEMO_*` ) ( `A..Z` ) ( `A-Z` ) ( `DEMO+` ) ( `demo_agent` ) ) INTO DATA(process).
      assert_role_rejected( authorizations = `{"object":"ZAIB_PROC","fields":[{"field":"ZAIB_PNAM","values":["` && process &&
                                             `"]},{"field":"ACTVT","values":["16"]}]}`
                            text = `ZAIB_PNAM: ` ).
    ENDLOOP.
    assert_role_rejected( authorizations = `{"object":"ZAIB_PROC","fields":[{"field":"ACTVT","values":["16"]}]}`
                          text = `ZAIB_PNAM is missing` ).
  ENDMETHOD.
  METHOD role_for_maintenance.
    cl_abap_unit_assert=>assert_equals(
      act = role_with( `{"object":"ZAIB_ACC","fields":[{"field":"ZAIB_ANAM","values":["TEST_1"]},` &&
                       `{"field":"ACTVT","values":["02"]}]},` &&
                       `{"object":"ZAIB_CONN","fields":[{"field":"ZAIB_CNAM","values":["TEST_1"]},` &&
                       `{"field":"ACTVT","values":["02"]}]},` &&
                       `{"object":"ZAIB_TOOL","fields":[{"field":"ZAIB_TSET","values":["TEST"]},` &&
                       `{"field":"ZAIB_TNAM","values":["TEST_ORDERS"]},{"field":"ACTVT","values":["02"]}]},` &&
                       `{"object":"ZAIB_LOCK","fields":[{"field":"ZAIB_LKIN","values":["A"]},` &&
                       `{"field":"ZAIB_LNAM","values":["TEST_1"]},{"field":"ACTVT","values":["03","05","95"]}]}` )
      exp = `{"role":"ZAIB_GEN_X","created":true}` ).
    cl_abap_unit_assert=>assert_equals( act = lines( new_role-values ) exp = 15 ).
  ENDMETHOD.
  METHOD maintenance_limits.
    LOOP AT VALUE string_table( ( `01` ) ( `03` ) ( `06` ) ) INTO DATA(activity).
      assert_role_rejected( authorizations = `{"object":"ZAIB_ACC","fields":[{"field":"ZAIB_ANAM","values":["TEST_1"]},` &&
                                             `{"field":"ACTVT","values":["` && activity && `"]}]}`
                            text = `only 02` ).
    ENDLOOP.
    assert_role_rejected( authorizations = `{"object":"ZAIB_LOCK","fields":[{"field":"ZAIB_LKIN","values":["A"]},` &&
                                           `{"field":"ZAIB_LNAM","values":["TEST_1"]},{"field":"ACTVT","values":["02"]}]}`
                          text = `only 03, 05, 95` ).
    assert_role_rejected( authorizations = `{"object":"ZAIB_TOOL","fields":[{"field":"ZAIB_TSET","values":["TEST"]},` &&
                                           `{"field":"ZAIB_TNAM","values":["X"]},{"field":"ACTVT","values":["01"]}]}`
                          text = `only 03, 02` ).
    assert_role_rejected( authorizations = `{"object":"ZAIB_CONN","fields":[{"field":"ZAIB_CNAM","values":["TEST*"]},` &&
                                           `{"field":"ACTVT","values":["02"]}]}`
                          text = `only single values` ).
    assert_role_rejected( authorizations = `{"object":"ZAIB_CONN","fields":[{"field":"ZAIB_CNAM","values":["TEST+"]},` &&
                                           `{"field":"ACTVT","values":["02"]}]}`
                          text = `full names only` ).
    " Nobody opens or unlocks this package with a role of this tool
    assert_role_rejected( authorizations = `{"object":"ZAIB_ACC","fields":[{"field":"ZAIB_ANAM","values":["USER_ADMIN"]},` &&
                                           `{"field":"ACTVT","values":["02"]}]}`
                          text = `cannot be granted` ).
    assert_role_rejected( authorizations = `{"object":"ZAIB_LOCK","fields":[{"field":"ZAIB_LKIN","values":["T"]},` &&
                                           `{"field":"ZAIB_LNAM","values":["USER_ADMIN_CREATE_ROLE"]},` &&
                                           `{"field":"ACTVT","values":["95"]}]}`
                          text = `cannot be granted` ).
  ENDMETHOD.
  METHOD no_wildcards.
    assert_role_rejected( authorizations = `{"object":"ZAIB_DEMO","fields":[{"field":"ZAIB_VKORG","values":["2*"]},` &&
                                           `{"field":"ACTVT","values":["03"]}]}`
                          text = `only single values` ).
  ENDMETHOD.
  METHOD admin_cannot_be_granted.
    assert_role_rejected( authorizations = `{"object":"ZAIB_TOOL","fields":[{"field":"ZAIB_TSET","values":["USER_ADMIN"]},` &&
                                           `{"field":"ZAIB_TNAM","values":["X"]},{"field":"ACTVT","values":["03"]}]}`
                          text = `cannot be granted` ).
  ENDMETHOD.
  METHOD fields_must_be_complete.
    assert_role_rejected( authorizations = `{"object":"ZAIB_DEMO","fields":[{"field":"ACTVT","values":["03"]}]}`
                          text = `ZAIB_VKORG is missing` ).
    assert_role_rejected( authorizations = `{"object":"ZAIB_DEMO","fields":[{"field":"OTHER","values":["1"]}]}`
                          text = `has no field OTHER` ).
  ENDMETHOD.

  METHOD user_with_role.
    DATA(answer) = create_user( `{"name":"ZAIB_C","lastName":"Test","roles":["ZAIB_GEN_OLD"],"userType":"system"}` ).
    cl_abap_unit_assert=>assert_true( act = xsdbool( answer CP `*"created":true*` ) msg = answer ).
    cl_abap_unit_assert=>assert_equals( act = new_user-type exp = 'B' ).
    cl_abap_unit_assert=>assert_equals( act = new_user-roles exp = VALUE string_table( ( `ZAIB_GEN_OLD` ) ) ).
    cl_abap_unit_assert=>assert_not_initial( new_user-valid_to ).
  ENDMETHOD.
  METHOD user_names.
    LOOP AT VALUE string_table( ( `DDIC_NEW` ) ( `ZAIB_c` ) ( `ZAIB_OLD` ) ) INTO DATA(name).
      DATA(answer) = create_user( `{"name":"` && name && `","lastName":"Test","roles":["ZAIB_GEN_OLD"]}` ).
      cl_abap_unit_assert=>assert_true( act = xsdbool( answer CP `ERROR *` ) msg = name ).
    ENDLOOP.
    cl_abap_unit_assert=>assert_initial( new_user ).
  ENDMETHOD.
  METHOD user_needs_generated_role.
    LOOP AT VALUE string_table( ( `SAP_ALL_ROLE` ) ( `ZAIB_GEN_NONE` ) ) INTO DATA(role).
      DATA(answer) = create_user( `{"name":"ZAIB_C","lastName":"Test","roles":["` && role && `"]}` ).
      cl_abap_unit_assert=>assert_true( act = xsdbool( answer CP `ERROR *` ) msg = role ).
    ENDLOOP.
    cl_abap_unit_assert=>assert_initial( new_user ).
  ENDMETHOD.
  METHOD validity_is_limited.
    DATA(rules) = NEW zcl_aib_user_admin_rules( me ).
    TRY.
        cl_abap_unit_assert=>assert_equals(
          act = rules->read_user( input = VALUE #( name = 'ZAIB_C' valid_days = 90 ) today = '20260101' )-valid_to
          exp = '20260401' ).
      CATCH zcx_aib_tool INTO DATA(error).
        cl_abap_unit_assert=>fail( error->get_text( ) ).
    ENDTRY.
    create_user( `{"name":"ZAIB_C","lastName":"T","roles":["ZAIB_GEN_OLD"]}` ).
    DATA valid_to TYPE d.
    valid_to = cl_abap_context_info=>get_system_date( ) + 30.
    cl_abap_unit_assert=>assert_equals( act = new_user-valid_to exp = valid_to ).
    LOOP AT VALUE string_table( ( `0` ) ( `91` ) ( `-1` ) ( `99999999999` ) ) INTO DATA(days).
      DATA(answer) = create_user( `{"name":"ZAIB_C","lastName":"T","roles":["ZAIB_GEN_OLD"],"validDays":` && days && `}` ).
      cl_abap_unit_assert=>assert_true( act = xsdbool( answer CP `ERROR validDays*` ) msg = days ).
    ENDLOOP.
  ENDMETHOD.
  METHOD no_password_input.
    DATA(answer) = create_user( `{"name":"ZAIB_C","lastName":"T","roles":["ZAIB_GEN_OLD"],"password":"x"}` ).
    cl_abap_unit_assert=>assert_equals( act = answer exp = `ERROR password is unknown.` ).
  ENDMETHOD.
  METHOD no_password_by_default.
    LOOP AT VALUE string_table( ( `` ) ( `,"passwordType":"none"` ) ) INTO DATA(type).
      DATA(answer) = create_user( `{"name":"ZAIB_C","lastName":"T","roles":["ZAIB_GEN_OLD"]` && type && `}` ).
      cl_abap_unit_assert=>assert_true( act = xsdbool( answer CS `has no password` ) msg = answer ).
      cl_abap_unit_assert=>assert_false( act = xsdbool( answer CS `"password"` ) msg = answer ).
      cl_abap_unit_assert=>assert_equals( act = new_user-password_type exp = zif_aib_user_admin_api=>password_type-none ).
    ENDLOOP.
  ENDMETHOD.
  METHOD generated_password.
    DATA(answer) = create_user( `{"name":"ZAIB_C","lastName":"T","roles":["ZAIB_GEN_OLD"],"passwordType":"productive"}` ).
    cl_abap_unit_assert=>assert_true( act = xsdbool( answer CS `"password":"Se\"cret1"` ) msg = answer ).
    cl_abap_unit_assert=>assert_equals( act = new_user-password_type
                                        exp = zif_aib_user_admin_api=>password_type-productive ).
    answer = create_user( `{"name":"ZAIB_C","lastName":"T","roles":["ZAIB_GEN_OLD"],"passwordType":"initial"}` ).
    cl_abap_unit_assert=>assert_true( act = xsdbool( answer CS `first logon` ) msg = answer ).
    cl_abap_unit_assert=>assert_equals( act = new_user-password_type exp = zif_aib_user_admin_api=>password_type-initial ).
    CLEAR new_user.
    answer = create_user( `{"name":"ZAIB_C","lastName":"T","roles":["ZAIB_GEN_OLD"],"passwordType":"secret"}` ).
    cl_abap_unit_assert=>assert_true( act = xsdbool( answer CP `ERROR *` ) msg = answer ).
    cl_abap_unit_assert=>assert_initial( new_user ).
  ENDMETHOD.
  METHOD never_in_production.
    productive = abap_true.
    assert_role_rejected( authorizations = `` text = `productive` ).
    DATA(answer) = create_user( `{"name":"ZAIB_C","lastName":"T","roles":["ZAIB_GEN_OLD"]}` ).
    cl_abap_unit_assert=>assert_true( xsdbool( answer CP `ERROR *productive*` ) ).
    cl_abap_unit_assert=>assert_initial( new_user ).
  ENDMETHOD.

  METHOD assigns_one_role.
    assignments = VALUE #( ( role = 'ZAIB_GEN_OTHER' valid_from = '20260101' valid_to = '99991231' ) ).
    DATA(answer) = assign_role( `{"user":"ZAIB_OLD","role":"ZAIB_GEN_OLD"}` ).
    cl_abap_unit_assert=>assert_true(
      act = xsdbool( answer CP `{"user":"ZAIB_OLD","role":"ZAIB_GEN_OLD","assigned":true,"validTo":"*` ) msg = answer ).
    cl_abap_unit_assert=>assert_equals( act = new_assignment-user exp = 'ZAIB_OLD' ).
    cl_abap_unit_assert=>assert_equals( act = new_assignment-role exp = 'ZAIB_GEN_OLD' ).
  ENDMETHOD.
  METHOD assign_needs_exact_names.
    " An existing user outside of the prefix, so only the rule can stop the call
    APPEND `DDIC` TO users.
    LOOP AT VALUE string_table( ( `{}` ) ( `{"user":"ZAIB_OLD"}` ) ( `{"role":"ZAIB_GEN_OLD"}` )
                                ( `{"user":"ZAIB_OLD","role":"ZAIB_GEN_OLD","profile":"X"}` ) ) INTO DATA(args).
      assert_assignment_rejected( args = args text = `` ).
    ENDLOOP.
    LOOP AT VALUE string_table( ( `DDIC` ) ( `ZAIB_*` ) ( `zaib_old` ) ( `ZAIB_NONE` ) ) INTO DATA(user).
      assert_assignment_rejected( args = `{"user":"` && user && `","role":"ZAIB_GEN_OLD"}` text = `` ).
    ENDLOOP.
    assert_assignment_rejected( args = `{"user":"ZAIB_NONE","role":"ZAIB_GEN_OLD"}` text = `does not exist` ).
    assert_assignment_rejected( args = `{"user":"ZAIB_OLD","role":"SAP_ALL_ROLE"}` text = `must start with ZAIB_GEN_` ).
    assert_assignment_rejected( args = `{"user":"ZAIB_OLD","role":"ZAIB_GEN_*"}` text = `must start with ZAIB_GEN_` ).
    assert_assignment_rejected( args = `{"user":"ZAIB_OLD","role":"ZAIB_GEN_NONE"}` text = `does not exist` ).
  ENDMETHOD.
  METHOD assign_not_twice.
    assignments = VALUE #( ( role = 'ZAIB_GEN_OLD' valid_from = '20260101' valid_to = '99991231' ) ).
    assert_assignment_rejected( args = `{"user":"ZAIB_OLD","role":"ZAIB_GEN_OLD"}` text = `already has role` ).
    " An expired assignment does not count
    assignments[ 1 ]-valid_to = '20260102'.
    DATA(answer) = assign_role( `{"user":"ZAIB_OLD","role":"ZAIB_GEN_OLD"}` ).
    cl_abap_unit_assert=>assert_true( act = xsdbool( answer CP `*"assigned":true*` ) msg = answer ).
  ENDMETHOD.
  METHOD assign_not_with_indirect_roles.
    assignments = VALUE #( ( role = 'OTHER' valid_from = '20260101' valid_to = '99991231' indirect = abap_true ) ).
    assert_assignment_rejected( args = `{"user":"ZAIB_OLD","role":"ZAIB_GEN_OLD"}` text = `composite role` ).
  ENDMETHOD.
  METHOD assign_not_to_own_user.
    TRY.
        NEW zcl_aib_user_admin_rules( me )->read_assignment(
          input  = VALUE #( user = 'ZAIB_OLD' role = 'ZAIB_GEN_OLD' )
          today  = '20260101'
          caller = `ZAIB_OLD` ).
        cl_abap_unit_assert=>fail( ).
      CATCH zcx_aib_tool INTO DATA(error).
        cl_abap_unit_assert=>assert_equals( act = error->get_text( ) exp = `You cannot assign a role to your own user.` ).
    ENDTRY.
  ENDMETHOD.
  METHOD assignment_ends_with_user.
    DATA(rules) = NEW zcl_aib_user_admin_rules( me ).
    DATA(input) = VALUE zcl_aib_user_admin_rules=>ty_assignment_input(
      user = 'ZAIB_OLD' role = 'ZAIB_GEN_OLD' valid_days = 90 ).
    TRY.
        cl_abap_unit_assert=>assert_equals(
          act = rules->read_assignment( input = input today = '20260101' caller = `X` )-valid_to exp = '20260401' ).
        user_end = '20260110'.
        cl_abap_unit_assert=>assert_equals(
          act = rules->read_assignment( input = input today = '20260101' caller = `X` )-valid_to exp = '20260110' ).
      CATCH zcx_aib_tool INTO DATA(error).
        cl_abap_unit_assert=>fail( error->get_text( ) ).
    ENDTRY.
    TRY.
        rules->read_assignment( input = input today = '20260111' caller = `X` ).
        cl_abap_unit_assert=>fail( ).
      CATCH zcx_aib_tool INTO error.
        cl_abap_unit_assert=>assert_equals( act = error->get_text( ) exp = `User ZAIB_OLD is not valid any more.` ).
    ENDTRY.
  ENDMETHOD.
  METHOD assignment_validity.
    LOOP AT VALUE string_table( ( `0` ) ( `91` ) ( `-1` ) ) INTO DATA(days).
      assert_assignment_rejected( args = `{"user":"ZAIB_OLD","role":"ZAIB_GEN_OLD","validDays":` && days && `}`
                                  text = `validDays` ).
    ENDLOOP.
  ENDMETHOD.
  METHOD no_assignment_in_production.
    productive = abap_true.
    assert_assignment_rejected( args = `{"user":"ZAIB_OLD","role":"ZAIB_GEN_OLD"}` text = `productive` ).
  ENDMETHOD.

  METHOD deletes_one_user.
    cl_abap_unit_assert=>assert_equals(
      act = run( tool = new_tool( zcl_aib_user_admin_tools=>source_of-delete_user ) args = `{"name":"ZAIB_OLD"}` )
      exp = `{"user":"ZAIB_OLD","deleted":true}` ).
    cl_abap_unit_assert=>assert_equals( act = deleted exp = `user ZAIB_OLD;` ).
  ENDMETHOD.
  METHOD deletes_one_role.
    cl_abap_unit_assert=>assert_equals(
      act = run( tool = new_tool( zcl_aib_user_admin_tools=>source_of-delete_role ) args = `{"name":"ZAIB_GEN_OLD"}` )
      exp = `{"role":"ZAIB_GEN_OLD","deleted":true}` ).
    cl_abap_unit_assert=>assert_equals( act = deleted exp = `role ZAIB_GEN_OLD;` ).
  ENDMETHOD.
  METHOD delete_needs_exact_name.
    " Existing objects outside of the prefix, so only the rule can stop the call
    APPEND `ZOTHER` TO users.
    APPEND `DDIC` TO users.
    LOOP AT VALUE string_table( ( `{}` ) ( `{"name":""}` ) ( `{"name":"ZAIB_"}` ) ( `{"name":"ZAIB_*"}` )
                                ( `{"name":"ZAIB_NONE"}` ) ( `{"name":"ZOTHER"}` ) ( `{"name":"DDIC"}` )
                                ( `{"name":"zaib_old"}` ) ( `{"name":"ZAIB_OLD "}` )
                                ( `{"name":["ZAIB_OLD"]}` ) ) INTO DATA(args).
      DATA(answer) = run( tool = new_tool( zcl_aib_user_admin_tools=>source_of-delete_user ) args = args ).
      cl_abap_unit_assert=>assert_true( act = xsdbool( answer CP `ERROR *` ) msg = args ).
    ENDLOOP.
    LOOP AT VALUE string_table( ( `{}` ) ( `{"name":""}` ) ( `{"name":"ZAIB_GEN_"}` ) ( `{"name":"ZAIB_GEN_*"}` )
                                ( `{"name":"ZAIB_GEN_NONE"}` ) ( `{"name":"SAP_ALL_ROLE"}` ) ) INTO args.
      answer = run( tool = new_tool( zcl_aib_user_admin_tools=>source_of-delete_role ) args = args ).
      cl_abap_unit_assert=>assert_true( act = xsdbool( answer CP `ERROR *` ) msg = args ).
    ENDLOOP.
    cl_abap_unit_assert=>assert_initial( deleted ).
  ENDMETHOD.
  METHOD keeps_own_user.
    TRY.
        NEW zcl_aib_user_admin_rules( me )->check_user_to_delete( name = `ZAIB_OLD` caller = `ZAIB_OLD` ).
        cl_abap_unit_assert=>fail( ).
      CATCH zcx_aib_tool INTO DATA(error).
        cl_abap_unit_assert=>assert_equals( act = error->get_text( ) exp = `You cannot delete your own user.` ).
    ENDTRY.
  ENDMETHOD.
  METHOD keeps_role_with_users.
    role_users = VALUE #( ( `ZAIB_OLD` ) ( `OTHER` ) ).
    DATA(answer) = run( tool = new_tool( zcl_aib_user_admin_tools=>source_of-delete_role ) args = `{"name":"ZAIB_GEN_OLD"}` ).
    cl_abap_unit_assert=>assert_equals(
      act = answer exp = `ERROR Role ZAIB_GEN_OLD still has 2 user(s), first ZAIB_OLD. Nothing deleted.` ).
    cl_abap_unit_assert=>assert_initial( deleted ).
  ENDMETHOD.
  METHOD no_delete_in_production.
    productive = abap_true.
    DATA(answer) = run( tool = new_tool( zcl_aib_user_admin_tools=>source_of-delete_user ) args = `{"name":"ZAIB_OLD"}` ).
    cl_abap_unit_assert=>assert_true( xsdbool( answer CP `ERROR *productive*` ) ).
    answer = run( tool = new_tool( zcl_aib_user_admin_tools=>source_of-delete_role ) args = `{"name":"ZAIB_GEN_OLD"}` ).
    cl_abap_unit_assert=>assert_true( xsdbool( answer CP `ERROR *productive*` ) ).
    cl_abap_unit_assert=>assert_initial( deleted ).
  ENDMETHOD.
  METHOD unknown_source.
    LOOP AT VALUE string_table( ( `` ) ( `DELETE_ALL` ) ) INTO DATA(source).
      DATA(answer) = run( tool = new_tool( CONV #( source ) ) args = `{"name":"ZAIB_OLD"}` ).
      cl_abap_unit_assert=>assert_true( act = xsdbool( answer CP `ERROR SOURCE *` ) msg = source ).
    ENDLOOP.
    cl_abap_unit_assert=>assert_initial( deleted ).
  ENDMETHOD.
  METHOD delete_is_own_activity.
    DATA tool TYPE REF TO zif_aib_tool.
    tool = new_tool( zcl_aib_user_admin_tools=>source_of-delete_user ).
    cl_abap_unit_assert=>assert_equals( act = tool->get_definition( )-activity exp = '06' ).
    tool = new_tool( zcl_aib_user_admin_tools=>source_of-delete_role ).
    cl_abap_unit_assert=>assert_equals( act = tool->get_definition( )-activity exp = '06' ).
  ENDMETHOD.
ENDCLASS.
