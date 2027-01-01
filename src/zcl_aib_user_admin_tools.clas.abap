"! All tools of this package. Each one is a local class that has the name of its SOURCE in ZAIB_TOOL:
"! CREATE_ROLE is local class LCL_CREATE_ROLE. CREATE_TOOL connects the two.
"! A new tool needs a local class, a constant in SOURCE_OF, a line in CREATE_TOOL and a row in ZAIB_TOOL.
CLASS zcl_aib_user_admin_tools DEFINITION PUBLIC INHERITING FROM zcl_aib_toolset FINAL CREATE PUBLIC.
  PUBLIC SECTION.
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
  PROTECTED SECTION.
    METHODS create_tool REDEFINITION.
  PRIVATE SECTION.
    DATA api TYPE REF TO zif_aib_user_admin_api.
ENDCLASS.
CLASS zcl_aib_user_admin_tools IMPLEMENTATION.
  METHOD constructor.
    super->constructor( ).
    me->api = api.
    IF api IS NOT BOUND.
      " By name: the tests off the SAP system run without this class
      CREATE OBJECT me->api TYPE ('ZCL_AIB_USER_ADMIN_SAP').
    ENDIF.
  ENDMETHOD.

  METHOD create_tool.
    CASE source.
      WHEN source_of-create_role.
        result = NEW lcl_create_role( api ).
      WHEN source_of-create_user.
        result = NEW lcl_create_user( api ).
      WHEN source_of-assign_role.
        result = NEW lcl_assign_role( api ).
      WHEN source_of-delete_role.
        result = NEW lcl_delete_role( api ).
      WHEN source_of-delete_user.
        result = NEW lcl_delete_user( api ).
    ENDCASE.
  ENDMETHOD.
ENDCLASS.
