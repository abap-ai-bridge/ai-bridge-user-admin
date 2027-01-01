"! All tools of this package, each one is a local class. Field SOURCE in ZAIB_TOOL says which one is meant.
"! The name tells where a tool is: SOURCE = CREATE_ROLE is local class LCL_CREATE_ROLE. CONFIGURE connects the two.
"! A new tool needs a local class, a constant in SOURCE_OF, a line in CONFIGURE and a row in ZAIB_TOOL.
CLASS zcl_aib_user_admin_tools DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    INTERFACES zif_aib_tool.
    INTERFACES zif_aib_tool_config.
    "! Values of SOURCE in ZAIB_TOOL
    CONSTANTS:
      BEGIN OF source_of,
        create_role TYPE zaib_tool-source VALUE 'CREATE_ROLE',
        create_user TYPE zaib_tool-source VALUE 'CREATE_USER',
        assign_role TYPE zaib_tool-source VALUE 'ASSIGN_ROLE',
        delete_role TYPE zaib_tool-source VALUE 'DELETE_ROLE',
        delete_user TYPE zaib_tool-source VALUE 'DELETE_USER',
      END OF source_of.
    METHODS constructor
      IMPORTING api TYPE REF TO zif_aib_user_admin_api OPTIONAL.
  PRIVATE SECTION.
    DATA api TYPE REF TO zif_aib_user_admin_api.
    "! The local class that belongs to SOURCE
    DATA local_tool TYPE REF TO zif_aib_tool.
    METHODS check_configured
      RAISING zcx_aib_tool.
ENDCLASS.
CLASS zcl_aib_user_admin_tools IMPLEMENTATION.
  METHOD constructor.
    me->api = api.
    IF api IS NOT BOUND.
      " By name: the tests off the SAP system run without this class
      CREATE OBJECT me->api TYPE ('ZCL_AIB_USER_ADMIN_SAP').
    ENDIF.
  ENDMETHOD.

  METHOD zif_aib_tool_config~configure.
    CLEAR local_tool.
    CASE source.
      WHEN source_of-create_role.
        local_tool = NEW lcl_create_role( api ).
      WHEN source_of-create_user.
        local_tool = NEW lcl_create_user( api ).
      WHEN source_of-assign_role.
        local_tool = NEW lcl_assign_role( api ).
      WHEN source_of-delete_role.
        local_tool = NEW lcl_delete_role( api ).
      WHEN source_of-delete_user.
        local_tool = NEW lcl_delete_user( api ).
    ENDCASE.
  ENDMETHOD.

  METHOD zif_aib_tool~get_definition.
    check_configured( ).
    result = local_tool->get_definition( ).
  ENDMETHOD.

  METHOD zif_aib_tool~execute.
    check_configured( ).
    result = local_tool->execute( request ).
  ENDMETHOD.

  METHOD check_configured.
    IF local_tool IS NOT BOUND.
      RAISE EXCEPTION NEW zcx_aib_tool( message = `SOURCE is empty or has no line in CONFIGURE of ZCL_AIB_USER_ADMIN_TOOLS.` ).
    ENDIF.
  ENDMETHOD.
ENDCLASS.
