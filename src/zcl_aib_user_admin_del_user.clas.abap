"! Deletes one user ZAIB_*. The limits are in ZCL_AIB_USER_ADMIN_RULES.
CLASS zcl_aib_user_admin_del_user DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    INTERFACES zif_aib_tool.
    METHODS constructor
      IMPORTING api TYPE REF TO zif_aib_user_admin_api OPTIONAL.
  PRIVATE SECTION.
    DATA api TYPE REF TO zif_aib_user_admin_api.
ENDCLASS.
CLASS zcl_aib_user_admin_del_user IMPLEMENTATION.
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
      `"name":{"type":"string","minLength":6,"maxLength":12,` &&
      `"description":"Full name of the user in upper case, starts with ZAIB_, no wildcards"}}}`.
    result-output_schema =
      `{"type":"object","required":["user","deleted"],"properties":{` &&
      `"user":{"type":"string"},"deleted":{"type":"boolean"}}}`.
  ENDMETHOD.

  METHOD zif_aib_tool~execute.
    DATA(name) = NEW zcl_aib_user_admin_rules( api )->read_user_to_delete( args_json = request-args_json
                                                                           caller    = |{ sy-uname }| ).
    api->delete_user( name ).
    result-json = |\{"user":{ zcl_aib_json=>quote( name ) },"deleted":true\}|.
    result-row_count = 1.
  ENDMETHOD.
ENDCLASS.
