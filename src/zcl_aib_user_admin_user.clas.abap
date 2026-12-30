"! Creates a user without password. Neither the model nor the audit ever sees a password,
"! an administrator sets it in SU01.
"! The SAP functions behind it commit on their own. The audit entry is committed before.
CLASS zcl_aib_user_admin_user DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    INTERFACES zif_aib_tool.
    METHODS constructor
      IMPORTING api TYPE REF TO zif_aib_user_admin_api OPTIONAL.
  PRIVATE SECTION.
    DATA api TYPE REF TO zif_aib_user_admin_api.
ENDCLASS.
CLASS zcl_aib_user_admin_user IMPLEMENTATION.
  METHOD constructor.
    me->api = api.
    IF api IS NOT BOUND.
      " By name: the tests off the SAP system run without this class
      CREATE OBJECT me->api TYPE ('ZCL_AIB_USER_ADMIN_SAP').
    ENDIF.
  ENDMETHOD.

  METHOD zif_aib_tool~get_definition.
    result-activity = zif_aib_tool=>activity_create.
    result-input_schema =
      `{"type":"object","additionalProperties":false,"required":["name","lastName","roles"],"properties":{` &&
      `"name":{"type":"string","minLength":6,"maxLength":12,` &&
      `"description":"Name of the new user in upper case, starts with ZAIB_"},` &&
      `"lastName":{"type":"string","minLength":1,"maxLength":40},` &&
      `"roles":{"type":"array","minItems":1,"maxItems":10,"description":"Existing roles, start with ZAIB_GEN_",` &&
      `"items":{"type":"string","maxLength":30}},` &&
      `"userType":{"type":"string","enum":["dialog","system"],` &&
      `"description":"dialog (default) for people, system for tests and technical access"},` &&
      |"validDays":\{"type":"integer","description":"1 to { zcl_aib_user_admin_rules=>max_days }, | &&
      |default { zcl_aib_user_admin_rules=>default_days }"\}\}\}|.
    result-output_schema =
      `{"type":"object","required":["user","created","validTo","nextStep"],"properties":{` &&
      `"user":{"type":"string"},"created":{"type":"boolean"},"validTo":{"type":"string"},` &&
      `"nextStep":{"type":"string"}}}`.
  ENDMETHOD.

  METHOD zif_aib_tool~execute.
    DATA(user) = NEW zcl_aib_user_admin_rules( api )->read_user( args_json = request-args_json
                                                             today     = cl_abap_context_info=>get_system_date( ) ).
    api->create_user( user ).
    result-json = |\{"user":{ zcl_aib_json=>quote( |{ user-name }| ) },"created":true,| &&
                  |"validTo":"{ user-valid_to(4) }-{ user-valid_to+4(2) }-{ user-valid_to+6(2) }",| &&
                  |"nextStep":"The user has no password. An administrator sets it in transaction SU01."\}|.
    result-row_count = 1.
  ENDMETHOD.
ENDCLASS.
