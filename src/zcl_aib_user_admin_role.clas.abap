"! Creates a role for users of the AI Bridge
CLASS zcl_aib_user_admin_role DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    INTERFACES zif_aib_tool.
    METHODS constructor
      IMPORTING api TYPE REF TO zif_aib_user_admin_api OPTIONAL.
  PRIVATE SECTION.
    DATA api TYPE REF TO zif_aib_user_admin_api.
ENDCLASS.
CLASS zcl_aib_user_admin_role IMPLEMENTATION.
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
      `{"type":"object","additionalProperties":false,"required":["name","description"],"properties":{` &&
      `"name":{"type":"string","minLength":10,"maxLength":30,` &&
      `"description":"Name of the new role in upper case, starts with ZAIB_GEN_"},` &&
      `"description":{"type":"string","minLength":1,"maxLength":80,"description":"Short text of the role"},` &&
      `"authorizations":{"type":"array","maxItems":20,` &&
      `"description":"Leave it out for a role that may only call the server and sees no tool. ` &&
      `Tools need object ZAIB_TOOL with ZAIB_TSET (toolset), ZAIB_TNAM (tool name in upper case) and ACTVT 03.",` &&
      `"items":{"type":"object","additionalProperties":false,"required":["object","fields"],"properties":{` &&
      `"object":{"type":"string","maxLength":10,"description":"Authorization object, starts with ZAIB_"},` &&
      `"fields":{"type":"array","minItems":1,"maxItems":10,"description":"All fields of the object",` &&
      `"items":{"type":"object","additionalProperties":false,"required":["field","values"],"properties":{` &&
      `"field":{"type":"string","maxLength":10},` &&
      `"values":{"type":"array","minItems":1,"maxItems":50,"description":"Single values, no wildcards",` &&
      `"items":{"type":"string","minLength":1,"maxLength":40}}}}}}}}}}`.
    result-output_schema =
      `{"type":"object","required":["role","created"],"properties":{` &&
      `"role":{"type":"string"},"created":{"type":"boolean"}}}`.
  ENDMETHOD.

  METHOD zif_aib_tool~execute.
    DATA(role) = NEW zcl_aib_user_admin_rules( api )->read_role( request-args_json ).
    api->create_role( role ).
    result-json = |\{"role":{ zcl_aib_json=>quote( |{ role-name }| ) },"created":true\}|.
    result-row_count = 1.
  ENDMETHOD.
ENDCLASS.
