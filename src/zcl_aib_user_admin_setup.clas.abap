"! Start with F9 in ADT. Writes access point USER_ADMIN with all tools, touches no user and no role.
CLASS zcl_aib_user_admin_setup DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    INTERFACES if_oo_adt_classrun.
ENDCLASS.
CLASS zcl_aib_user_admin_setup IMPLEMENTATION.
  METHOD if_oo_adt_classrun~main.
    MODIFY zaib_access FROM @( VALUE #( access_id = 'USER_ADMIN' status = 'R' langu = 'E' calls_per_min = 10
      may_write = 'X' description = 'Users and roles'
      instructions = `Creates and deletes roles and users for the AI Bridge. Create the role first, then the user. ` &&
                     `An existing user gets one more role with user_admin_assign_role. ` &&
                     `Delete the users of a role first, then the role. Deleting cannot be undone. ` &&
                     `Show the person the exact name and the planned authorizations and wait for a yes before each call. ` &&
                     `Never ask for a password.` ) ).
    MODIFY zaib_toolset FROM @( VALUE #( toolset = 'USER_ADMIN' status = 'R' description = 'Users and roles' ) ).
    " INSERT, not MODIFY: the table has only key fields. An existing row just sets sy-subrc = 4.
    INSERT zaib_acc_toolset FROM @( VALUE #( access_id = 'USER_ADMIN' toolset = 'USER_ADMIN' ) ).
    MODIFY zaib_tool FROM @( VALUE #( tool_name = 'user_admin_create_role' toolset = 'USER_ADMIN' status = 'R'
      class_name = 'ZCL_AIB_USER_ADMIN_TOOLS' source = zcl_aib_user_admin_tools=>source_of-create_role
      description = 'Creates a new role ZAIB_GEN_* to use tools or to run processes of the AI Bridge.' ) ).
    MODIFY zaib_tool FROM @( VALUE #( tool_name = 'user_admin_create_user' toolset = 'USER_ADMIN' status = 'R'
      class_name = 'ZCL_AIB_USER_ADMIN_TOOLS' source = zcl_aib_user_admin_tools=>source_of-create_user
      description = 'Creates a new user ZAIB_* with existing roles ZAIB_GEN_*, on request with a generated password.' ) ).
    MODIFY zaib_tool FROM @( VALUE #( tool_name = 'user_admin_assign_role' toolset = 'USER_ADMIN' status = 'R'
      class_name = 'ZCL_AIB_USER_ADMIN_TOOLS' source = zcl_aib_user_admin_tools=>source_of-assign_role
      description = 'Adds one existing role ZAIB_GEN_* to an existing user ZAIB_*. The other roles stay.' ) ).
    MODIFY zaib_tool FROM @( VALUE #( tool_name = 'user_admin_delete_role' toolset = 'USER_ADMIN' status = 'R'
      class_name = 'ZCL_AIB_USER_ADMIN_TOOLS' source = zcl_aib_user_admin_tools=>source_of-delete_role
      description = 'Deletes one role ZAIB_GEN_* that has no users any more. Cannot be undone.' ) ).
    MODIFY zaib_tool FROM @( VALUE #( tool_name = 'user_admin_delete_user' toolset = 'USER_ADMIN' status = 'R'
      class_name = 'ZCL_AIB_USER_ADMIN_TOOLS' source = zcl_aib_user_admin_tools=>source_of-delete_user
      description = 'Deletes one user ZAIB_*. Cannot be undone.' ) ).
    out->write( `Access point USER_ADMIN written with the tools to create, assign and delete.` ).
    DATA(authorizer) = CAST zif_aib_authorizer( NEW zcl_aib_authorizer( ) ).
    IF authorizer->may_use_tool( toolset = 'USER_ADMIN' tool = 'user_admin_create_role'
                                 activity = zif_aib_tool=>activity_create ) = abap_true.
      out->write( |{ sy-uname } may create roles and users with the tools.| ).
    ELSE.
      out->write( |{ sy-uname } needs ZAIB_TOOL for toolset USER_ADMIN with activities 01 and 03.| ).
    ENDIF.
    IF authorizer->may_use_tool( toolset = 'USER_ADMIN' tool = 'user_admin_delete_user'
                                 activity = zif_aib_tool=>activity_delete ) = abap_true.
      out->write( |{ sy-uname } may delete roles and users with the tools.| ).
    ELSE.
      out->write( |{ sy-uname } needs ZAIB_TOOL for toolset USER_ADMIN with activities 03 and 06 to delete.| ).
    ENDIF.
  ENDMETHOD.
ENDCLASS.
