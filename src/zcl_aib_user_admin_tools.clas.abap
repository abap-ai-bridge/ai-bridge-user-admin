"! All tools of this package. SOURCE in ZAIB_TOOL says which one is meant.
"! A new tool is a local class and one line in CONFIGURE, not another global class.
CLASS zcl_aib_user_admin_tools DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    INTERFACES zif_aib_tool.
    INTERFACES zif_aib_tool_config.
    CONSTANTS:
      BEGIN OF tools,
        create_role TYPE zaib_tool-source VALUE 'CREATE_ROLE',
        create_user TYPE zaib_tool-source VALUE 'CREATE_USER',
        assign_role TYPE zaib_tool-source VALUE 'ASSIGN_ROLE',
        delete_role TYPE zaib_tool-source VALUE 'DELETE_ROLE',
        delete_user TYPE zaib_tool-source VALUE 'DELETE_USER',
      END OF tools.
    METHODS constructor
      IMPORTING api TYPE REF TO zif_aib_user_admin_api OPTIONAL.
  PRIVATE SECTION.
    DATA api TYPE REF TO zif_aib_user_admin_api.
    DATA tool TYPE REF TO zif_aib_tool.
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
    CLEAR me->tool.
    CASE source.
      WHEN tools-create_role.
        me->tool = NEW lcl_create_role( api ).
      WHEN tools-create_user.
        me->tool = NEW lcl_create_user( api ).
      WHEN tools-assign_role.
        me->tool = NEW lcl_assign_role( api ).
      WHEN tools-delete_role.
        me->tool = NEW lcl_delete_role( api ).
      WHEN tools-delete_user.
        me->tool = NEW lcl_delete_user( api ).
    ENDCASE.
  ENDMETHOD.

  METHOD zif_aib_tool~get_definition.
    check_configured( ).
    result = me->tool->get_definition( ).
  ENDMETHOD.

  METHOD zif_aib_tool~execute.
    check_configured( ).
    result = me->tool->execute( request ).
  ENDMETHOD.

  METHOD check_configured.
    IF me->tool IS NOT BOUND.
      RAISE EXCEPTION NEW zcx_aib_tool( message = `SOURCE is empty or names no tool of ZCL_AIB_USER_ADMIN_TOOLS.` ).
    ENDIF.
  ENDMETHOD.
ENDCLASS.
