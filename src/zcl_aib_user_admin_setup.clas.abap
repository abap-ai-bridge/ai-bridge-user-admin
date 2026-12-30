"! Start with F9 in ADT. Writes access point USER_ADMIN with both tools, creates no user and no role.
CLASS zcl_aib_user_admin_setup DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    INTERFACES if_oo_adt_classrun.
ENDCLASS.
CLASS zcl_aib_user_admin_setup IMPLEMENTATION.
  METHOD if_oo_adt_classrun~main.
    MODIFY zaib_access FROM @( VALUE #( access_id = 'USER_ADMIN' status = 'R' langu = 'E' calls_per_min = 10
      may_write = 'X' description = 'Users and roles'
      instructions = `Creates roles and users for the AI Bridge. Create the role first, then the user. ` &&
                     `Show the person the planned name and authorizations and wait for a yes before each call. ` &&
                     `Never ask for a password.` ) ).
    MODIFY zaib_toolset FROM @( VALUE #( toolset = 'USER_ADMIN' status = 'R' description = 'Users and roles' ) ).
    " INSERT, not MODIFY: the table has only key fields. An existing row just sets sy-subrc = 4.
    INSERT zaib_acc_toolset FROM @( VALUE #( access_id = 'USER_ADMIN' toolset = 'USER_ADMIN' ) ).
    MODIFY zaib_tool FROM @( VALUE #( tool_name = 'user_admin_create_role' toolset = 'USER_ADMIN' status = 'R'
      class_name = 'ZCL_AIB_USER_ADMIN_ROLE'
      description = 'Creates a new role ZAIB_GEN_* with display authorizations for tools of the AI Bridge.' ) ).
    MODIFY zaib_tool FROM @( VALUE #( tool_name = 'user_admin_create_user' toolset = 'USER_ADMIN' status = 'R'
      class_name = 'ZCL_AIB_USER_ADMIN_USER'
      description = 'Creates a new user ZAIB_* without password and assigns existing roles ZAIB_GEN_*.' ) ).
    out->write( `Access point USER_ADMIN written with user_admin_create_role and user_admin_create_user.` ).
    DATA(authorizer) = CAST zif_aib_authorizer( NEW zcl_aib_authorizer( ) ).
    IF authorizer->may_use_tool( toolset = 'USER_ADMIN' tool = 'user_admin_create_role'
                                 activity = zif_aib_tool=>activity_create ) = abap_true.
      out->write( |{ sy-uname } may create roles and users with the tools.| ).
    ELSE.
      out->write( |{ sy-uname } needs ZAIB_TOOL for toolset USER_ADMIN with activities 01 and 03.| ).
    ENDIF.
  ENDMETHOD.
ENDCLASS.
