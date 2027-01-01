"! What the tools have in common: one local class per tool, named after its SOURCE in ZAIB_TOOL.
"! The limits are in ZCL_AIB_USER_ADMIN_RULES.
CLASS lcl_tool DEFINITION ABSTRACT.
  PUBLIC SECTION.
    INTERFACES zif_aib_tool ABSTRACT METHODS get_definition execute.
    METHODS constructor
      IMPORTING api TYPE REF TO zif_aib_user_admin_api.
  PROTECTED SECTION.
    DATA api TYPE REF TO zif_aib_user_admin_api.
ENDCLASS.
CLASS lcl_tool IMPLEMENTATION.
  METHOD constructor.
    me->api = api.
  ENDMETHOD.
ENDCLASS.

"! SOURCE = CREATE_ROLE
"! Creates a role for users of the AI Bridge
CLASS lcl_create_role DEFINITION INHERITING FROM lcl_tool FINAL.
  PUBLIC SECTION.
    METHODS zif_aib_tool~get_definition REDEFINITION.
    METHODS zif_aib_tool~execute REDEFINITION.
ENDCLASS.
CLASS lcl_create_role IMPLEMENTATION.
  METHOD zif_aib_tool~get_definition.
    result-activity = zif_aib_tool=>activity_create.
    result-input_schema =
      `{"type":"object","additionalProperties":false,"required":["name","description"],"properties":{` &&
      `"name":{"type":"string","minLength":10,"maxLength":30,` &&
      `"description":"Name of the new role in upper case, starts with ZAIB_GEN_"},` &&
      `"description":{"type":"string","minLength":1,"maxLength":80,"description":"Short text of the role"},` &&
      `"authorizations":{"type":"array","maxItems":20,` &&
      `"description":"Leave it out for a role that may only call the server and sees no tool. ` &&
      `Tools need object ZAIB_TOOL with ZAIB_TSET (toolset), ZAIB_TNAM (tool name in upper case) and ACTVT 03. ` &&
      `Processes need object ZAIB_PROC with ZAIB_PNAM (process name) and ACTVT 16. ` &&
      `The maintenance app needs ACTVT 02 of ZAIB_TOOL (toolset), ZAIB_ACC (access point) or ZAIB_CONN (connection), ` &&
      `locks need ZAIB_LOCK with 03 display, 05 lock, 95 unlock. Only full names.",` &&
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

"! SOURCE = CREATE_USER
"! Creates a user, on request with a password. The password is never an input, because the audit stores the input.
"! It is only in the answer, so the client and its model see it once. The audit does not store answers.
"! The SAP functions behind it commit on their own. The audit entry is committed before.
CLASS lcl_create_user DEFINITION INHERITING FROM lcl_tool FINAL.
  PUBLIC SECTION.
    METHODS zif_aib_tool~get_definition REDEFINITION.
    METHODS zif_aib_tool~execute REDEFINITION.
ENDCLASS.
CLASS lcl_create_user IMPLEMENTATION.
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
      |default { zcl_aib_user_admin_rules=>default_days }"\},| &&
      `"passwordType":{"type":"string","enum":["none","initial","productive"],` &&
      `"description":"none (default): no logon with a password. initial: generated, must be changed at the first logon. ` &&
      `productive: generated, works at once, for automatic tests. The answer shows it once."}}}`.
    result-output_schema =
      `{"type":"object","required":["user","created","validTo","nextStep"],"properties":{` &&
      `"password":{"type":"string"},` &&
      `"user":{"type":"string"},"created":{"type":"boolean"},"validTo":{"type":"string"},` &&
      `"nextStep":{"type":"string"}}}`.
  ENDMETHOD.

  METHOD zif_aib_tool~execute.
    DATA(user) = NEW zcl_aib_user_admin_rules( api )->read_user( args_json = request-args_json
                                                             today     = cl_abap_context_info=>get_system_date( ) ).
    DATA(password) = api->create_user( user ).
    DATA(next_step) = SWITCH string( user-password_type
      WHEN zif_aib_user_admin_api=>password_type-initial
      THEN `Store the password safely, it is not shown again. The user must change it at the first logon.`
      WHEN zif_aib_user_admin_api=>password_type-productive
      THEN `Store the password safely, it is not shown again.`
      ELSE `The user has no password. An administrator sets it in transaction SU01.` ).
    result-json = |\{"user":{ zcl_aib_json=>quote( |{ user-name }| ) },"created":true,| &&
                  |"validTo":"{ user-valid_to(4) }-{ user-valid_to+4(2) }-{ user-valid_to+6(2) }",| &&
                  COND string( WHEN password IS NOT INITIAL
                               THEN |"password":{ zcl_aib_json=>quote( |{ password }| ) },| ) &&
                  |"nextStep":{ zcl_aib_json=>quote( next_step ) }\}|.
    result-row_count = 1.
  ENDMETHOD.
ENDCLASS.

"! SOURCE = ASSIGN_ROLE
"! Adds one role to an existing user, the other roles stay. The SAP function commits on its own.
CLASS lcl_assign_role DEFINITION INHERITING FROM lcl_tool FINAL.
  PUBLIC SECTION.
    METHODS zif_aib_tool~get_definition REDEFINITION.
    METHODS zif_aib_tool~execute REDEFINITION.
ENDCLASS.
CLASS lcl_assign_role IMPLEMENTATION.
  METHOD zif_aib_tool~get_definition.
    result-activity = zif_aib_tool=>activity_create.
    result-input_schema =
      `{"type":"object","additionalProperties":false,"required":["user","role"],"properties":{` &&
      `"user":{"type":"string","minLength":6,"maxLength":12,` &&
      `"description":"Existing user in upper case, starts with ZAIB_"},` &&
      `"role":{"type":"string","minLength":10,"maxLength":30,` &&
      `"description":"Existing role in upper case, starts with ZAIB_GEN_"},` &&
      |"validDays":\{"type":"integer","description":"1 to { zcl_aib_user_admin_rules=>max_days }, | &&
      |default { zcl_aib_user_admin_rules=>default_days }, never longer than the user"\}\}\}|.
    result-output_schema =
      `{"type":"object","required":["user","role","assigned","validTo"],"properties":{` &&
      `"user":{"type":"string"},"role":{"type":"string"},"assigned":{"type":"boolean"},` &&
      `"validTo":{"type":"string"}}}`.
  ENDMETHOD.

  METHOD zif_aib_tool~execute.
    DATA(assignment) = NEW zcl_aib_user_admin_rules( api )->read_assignment(
      args_json = request-args_json
      today     = cl_abap_context_info=>get_system_date( )
      caller    = |{ sy-uname }| ).
    api->assign_role( assignment ).
    DATA(valid_to) = assignment-valid_to.
    result-json = |\{"user":{ zcl_aib_json=>quote( |{ assignment-user }| ) },| &&
                  |"role":{ zcl_aib_json=>quote( |{ assignment-role }| ) },"assigned":true,| &&
                  |"validTo":"{ valid_to(4) }-{ valid_to+4(2) }-{ valid_to+6(2) }"\}|.
    result-row_count = 1.
  ENDMETHOD.
ENDCLASS.

"! SOURCE = DELETE_ROLE
"! Deletes one role ZAIB_GEN_*
CLASS lcl_delete_role DEFINITION INHERITING FROM lcl_tool FINAL.
  PUBLIC SECTION.
    METHODS zif_aib_tool~get_definition REDEFINITION.
    METHODS zif_aib_tool~execute REDEFINITION.
ENDCLASS.
CLASS lcl_delete_role IMPLEMENTATION.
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

"! SOURCE = DELETE_USER
"! Deletes one user ZAIB_*
CLASS lcl_delete_user DEFINITION INHERITING FROM lcl_tool FINAL.
  PUBLIC SECTION.
    METHODS zif_aib_tool~get_definition REDEFINITION.
    METHODS zif_aib_tool~execute REDEFINITION.
ENDCLASS.
CLASS lcl_delete_user IMPLEMENTATION.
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
