"! Deletes one role ZAIB_GEN_*. The limits are in ZCL_AIB_USER_ADMIN_RULES.
CLASS zcl_aib_user_admin_del_role DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    INTERFACES zif_aib_tool.
    METHODS constructor
      IMPORTING api TYPE REF TO zif_aib_user_admin_api OPTIONAL.
  PRIVATE SECTION.
    DATA api TYPE REF TO zif_aib_user_admin_api.
ENDCLASS.
CLASS zcl_aib_user_admin_del_role IMPLEMENTATION.
  METHOD constructor.
    me->api = api.
    IF api IS NOT BOUND.
      " By name: the tests off the SAP system run without this class
      CREATE OBJECT me->api TYPE ('ZCL_AIB_USER_ADMIN_SAP').
    ENDIF.
  ENDMETHOD.

  METHOD zif_aib_tool~get_definition.
    result-activity = zif_aib_tool=>activity_delete.
    result-input_schema =
      `{"type":"object","additionalProperties":false,"required":["name"],"properties":{` &&
      `"name":{"type":"string","minLength":10,"maxLength":30,` &&
      `"description":"Full name of the role in upper case, starts with ZAIB_GEN_, no wildcards"}}}`.
    result-output_schema =
      `{"type":"object","required":["role","deleted"],"properties":{` &&
      `"role":{"type":"string"},"deleted":{"type":"boolean"}}}`.
  ENDMETHOD.

  METHOD zif_aib_tool~execute.
    DATA(name) = NEW zcl_aib_user_admin_rules( api )->read_role_to_delete( request-args_json ).
    api->delete_role( name ).
    result-json = |\{"role":{ zcl_aib_json=>quote( name ) },"deleted":true\}|.
    result-row_count = 1.
  ENDMETHOD.
ENDCLASS.
