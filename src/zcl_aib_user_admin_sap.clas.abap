"! Calls the SAP functions for users and roles. They check the authorizations of the caller
"! (S_USER_GRP, S_USER_AGR, S_USER_AUT, S_USER_VAL, S_USER_PRO and others).
"! Not released for ABAP Cloud, therefore this class has the language version Standard ABAP.
CLASS zcl_aib_user_admin_sap DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    INTERFACES zif_aib_user_admin_api.
  PRIVATE SECTION.
    METHODS create_definition
      IMPORTING role TYPE zif_aib_user_admin_api=>ty_role
      RAISING   zcx_aib_tool.
    METHODS add_authorizations
      IMPORTING role TYPE zif_aib_user_admin_api=>ty_role
      RAISING   zcx_aib_tool
                cx_pfcg_role.
    METHODS generate_profile
      IMPORTING role TYPE zif_aib_user_admin_api=>ty_role
      RAISING   zcx_aib_tool.
    "! Only for the role that the same call has just created
    METHODS delete_new_role
      IMPORTING name          TYPE zif_aib_user_admin_api=>ty_role-name
      RETURNING VALUE(result) TYPE abap_bool.
    METHODS assign_roles
      IMPORTING user TYPE zif_aib_user_admin_api=>ty_user
      RAISING   zcx_aib_tool.
    "! Replaces the direct roles of the user with this list
    METHODS save_assignments
      IMPORTING user_name   TYPE zif_aib_user_admin_api=>ty_user-name
                assignments TYPE suid_tt_bapiagr
      RAISING   zcx_aib_tool.
    "! Reads back what the SAP function has saved: every role and its profile
    METHODS check_assignment
      IMPORTING user TYPE zif_aib_user_admin_api=>ty_user
      RAISING   zcx_aib_tool.
    "! Authorization to set a password that need not be changed, own activity in SAP
    METHODS check_productive_allowed
      RAISING zcx_aib_tool.
    METHODS generate_password
      RETURNING VALUE(result) TYPE zif_aib_user_admin_api=>ty_password
      RAISING   zcx_aib_tool.
    "! Reads back whether SAP has saved the password as initial or as productive
    METHODS check_password
      IMPORTING user TYPE zif_aib_user_admin_api=>ty_user
      RAISING   zcx_aib_tool.
    "! Only for the user that the same call has just created
    METHODS delete_new_user
      IMPORTING name          TYPE zif_aib_user_admin_api=>ty_user-name
      RETURNING VALUE(result) TYPE abap_bool.
    METHODS raise_role_errors
      IMPORTING messages TYPE REF TO if_spcg_msg_buffer
      RAISING   zcx_aib_tool.
    METHODS raise_errors
      IMPORTING messages TYPE bapirettab
                prefix   TYPE string DEFAULT ``
      RAISING   zcx_aib_tool.
ENDCLASS.
CLASS zcl_aib_user_admin_sap IMPLEMENTATION.
  METHOD zif_aib_user_admin_api~is_productive.
    SELECT SINGLE cccategory FROM t000 WHERE mandt = @sy-mandt INTO @DATA(category).
    result = xsdbool( sy-subrc <> 0 OR category = 'P' ).
  ENDMETHOD.

  METHOD zif_aib_user_admin_api~get_fields.
    DATA name TYPE tobj-objct.
    name = object.
    SELECT SINGLE fiel1, fiel2, fiel3, fiel4, fiel5, fiel6, fiel7, fiel8, fiel9, fiel0
      FROM tobj WHERE objct = @name INTO @DATA(fields).
    IF sy-subrc <> 0.
      RETURN.
    ENDIF.
    DO 10 TIMES.
      ASSIGN COMPONENT sy-index OF STRUCTURE fields TO FIELD-SYMBOL(<field>).
      IF <field> IS NOT INITIAL.
        APPEND |{ <field> }| TO result.
      ENDIF.
    ENDDO.
  ENDMETHOD.

  METHOD zif_aib_user_admin_api~role_exists.
    DATA role_name TYPE agr_define-agr_name.
    role_name = name.
    SELECT SINGLE @abap_true FROM agr_define WHERE agr_name = @role_name INTO @result.
  ENDMETHOD.

  METHOD zif_aib_user_admin_api~user_exists.
    DATA user_name TYPE usr02-bname.
    user_name = name.
    SELECT SINGLE @abap_true FROM usr02 WHERE bname = @user_name INTO @result.
  ENDMETHOD.

  METHOD zif_aib_user_admin_api~create_role.
    create_definition( role ).
    " The definition is committed now. Whatever fails below must not leave a role behind.
    TRY.
        add_authorizations( role ).
        generate_profile( role ).
      CATCH zcx_aib_tool cx_pfcg_role cx_sy_dyn_call_error INTO DATA(error).
        DATA(reason) = error->get_text( ).
        IF delete_new_role( role-name ) = abap_false.
          reason = |{ reason } The incomplete role { role-name } remains, delete it in PFCG.|.
        ENDIF.
        RAISE EXCEPTION NEW zcx_aib_tool( message = |Role not created: { reason }| previous = error ).
    ENDTRY.
  ENDMETHOD.

  METHOD delete_new_role.
    cl_pfcg_role_factory=>cleanup( ). " releases the lock
    TRY.
        zif_aib_user_admin_api~delete_role( |{ name }| ).
        result = abap_true.
      CATCH zcx_aib_tool.
        result = abap_false. " the caller reports the first error
    ENDTRY.
  ENDMETHOD.

  METHOD zif_aib_user_admin_api~get_role_users.
    DATA role_name TYPE agr_users-agr_name.
    role_name = name.
    SELECT DISTINCT uname FROM agr_users WHERE agr_name = @role_name ORDER BY uname INTO TABLE @DATA(users).
    result = VALUE #( FOR user IN users ( |{ user-uname }| ) ).
  ENDMETHOD.

  METHOD zif_aib_user_admin_api~get_user_end.
    DATA user_name TYPE usr02-bname.
    user_name = name.
    SELECT SINGLE gltgb FROM usr02 WHERE bname = @user_name INTO @result.
  ENDMETHOD.

  METHOD zif_aib_user_admin_api~get_assignments.
    DATA user_name TYPE agr_users-uname.
    user_name = name.
    SELECT agr_name, from_dat, to_dat, org_flag, col_flag FROM agr_users
      WHERE uname = @user_name ORDER BY agr_name, from_dat, to_dat INTO TABLE @DATA(rows).
    result = VALUE #( FOR row IN rows ( role = row-agr_name valid_from = row-from_dat valid_to = row-to_dat
      indirect = xsdbool( row-org_flag IS NOT INITIAL OR row-col_flag IS NOT INITIAL ) ) ).
  ENDMETHOD.

  METHOD zif_aib_user_admin_api~assign_role.
    DATA assignments TYPE suid_tt_bapiagr.
    DATA reason TYPE string.
    DATA(before) = zif_aib_user_admin_api~get_assignments( |{ assignment-user }| ).
    LOOP AT before INTO DATA(row).
      APPEND VALUE #( agr_name = row-role from_dat = row-valid_from to_dat = row-valid_to ) TO assignments.
    ENDLOOP.
    APPEND VALUE #( agr_name = assignment-role from_dat = sy-datum to_dat = assignment-valid_to ) TO assignments.
    TRY.
        save_assignments( user_name = assignment-user assignments = assignments ).
      CATCH zcx_aib_tool INTO DATA(error).
        reason = error->get_text( ).
    ENDTRY.
    " The function commits also when it reports a warning, so look at the old roles in every case
    DATA(after) = zif_aib_user_admin_api~get_assignments( |{ assignment-user }| ).
    LOOP AT before INTO row.
      IF NOT line_exists( after[ role = row-role valid_from = row-valid_from valid_to = row-valid_to ] ).
        RAISE EXCEPTION NEW zcx_aib_tool( previous = error message =
          |User { assignment-user } has lost role { row-role }, assign it again in SU01. { reason }| ).
      ENDIF.
    ENDLOOP.
    IF error IS BOUND.
      RAISE EXCEPTION error.
    ENDIF.
    check_assignment( VALUE #( name = assignment-user roles = VALUE #( ( |{ assignment-role }| ) ) ) ).
  ENDMETHOD.

  METHOD zif_aib_user_admin_api~delete_role.
    DATA messages TYPE sprot_u_tab.
    DATA errors TYPE bapirettab.
    CALL FUNCTION 'PRGN_ACTIVITY_GROUP_DELETE'
      EXPORTING
        activity_group = CONV agr_name( name )
        show_dialog    = space
      TABLES
        messages       = messages
      EXCEPTIONS
        OTHERS         = 1.
    IF sy-subrc <> 0 AND sy-msgid IS NOT INITIAL.
      MESSAGE ID sy-msgid TYPE 'E' NUMBER sy-msgno WITH sy-msgv1 sy-msgv2 sy-msgv3 sy-msgv4 INTO DATA(text).
      APPEND VALUE #( type = 'E' message = text ) TO errors.
    ENDIF.
    IF zif_aib_user_admin_api~role_exists( name ) = abap_false.
      RETURN. " whatever is in the messages now is only a warning
    ENDIF.
    LOOP AT messages INTO DATA(message) WHERE severity = 'E'.
      MESSAGE ID message-ag TYPE 'E' NUMBER message-msgnr
        WITH message-var1 message-var2 message-var3 message-var4 INTO text.
      APPEND VALUE #( type = 'E' message = text ) TO errors.
    ENDLOOP.
    raise_errors( messages = errors prefix = `Role not deleted: ` ).
    RAISE EXCEPTION NEW zcx_aib_tool( message = `Role not deleted, the SAP function gave no reason.` ).
  ENDMETHOD.

  METHOD create_definition.
    DATA return TYPE bapirettab.
    CALL FUNCTION 'PRGN_RFC_CREATE_AGR_MULTIPLE'
      EXPORTING
        activity_group      = CONV agr_name( role-name )
        activity_group_text = CONV agr_title( role-description )
        comment_text_line_1 = CONV agr_title( |Created by tool, ABAP AI Bridge, { sy-uname }| )
        no_dialog           = 'X'
      TABLES
        return              = return
      EXCEPTIONS
        OTHERS              = 1.
    DATA(failed) = xsdbool( sy-subrc <> 0 ).
    raise_errors( return ).
    IF failed = abap_true.
      RAISE EXCEPTION NEW zcx_aib_tool( message = `Role not created, the SAP function gave no reason.` ).
    ENDIF.
  ENDMETHOD.

  METHOD add_authorizations.
    DATA values TYPE if_pfcg_role=>node_tt_auth_values.
    cl_pfcg_role_factory=>retrieve_for_update(
      EXPORTING it_pfcg_role  = VALUE #( ( role = role-name ) )
      IMPORTING et_node_root  = DATA(roots)
                eo_msg_buffer = DATA(messages) ).
    IF roots IS INITIAL.
      raise_role_errors( messages ).
      RAISE EXCEPTION NEW zcx_aib_tool( message = `no authorization or role locked.` ).
    ENDIF.
    DATA(sap_role) = roots[ 1 ]-role_ref.
    LOOP AT role-values INTO DATA(row) GROUP BY ( auth_no = row-auth_no object = row-object ) INTO DATA(authorization).
      sap_role->if_pfcg_role_authorization~add_manual_auth(
        EXPORTING iv_object     = CONV #( authorization-object )
        IMPORTING es_auth_auths = DATA(new_authorization)
                  eo_msg_buffer = messages ).
      raise_role_errors( messages ).
      CLEAR values.
      LOOP AT GROUP authorization INTO DATA(member).
        APPEND VALUE #( field = member-field low = member-value change_mode = if_pfcg_role=>co_insert ) TO values.
      ENDLOOP.
      " S_START has its own maintenance dialog in PFCG. SAP has a separate method for such objects
      " and each of the two methods rejects the objects of the other one.
      IF authorization-object = if_pfcg_role=>co_obj_s_start.
        sap_role->if_pfcg_role_authorization~replace_values_for_one_auth(
          EXPORTING is_auth            = new_authorization
                    it_auth_values_all = values
          IMPORTING eo_msg_buffer      = messages ).
      ELSE.
        sap_role->if_pfcg_role_authorization~set_values_for_auth(
          EXPORTING is_auth        = new_authorization
                    it_auth_values = values
          IMPORTING et_auth_values = DATA(checked_values)
                    eo_msg_buffer  = messages ).
      ENDIF.
      raise_role_errors( messages ).
      " A rejected value does not always have a message
      IF line_exists( checked_values[ change_mode = if_pfcg_role=>co_failed_create ] ).
        RAISE EXCEPTION NEW zcx_aib_tool( message = |values of { authorization-object } were rejected.| ).
      ENDIF.
    ENDLOOP.
    cl_pfcg_role_factory=>do_check( IMPORTING ev_rejected = DATA(rejected) eo_msg_buffer = messages ).
    IF rejected = abap_false.
      cl_pfcg_role_factory=>do_save( EXPORTING iv_update_task = abap_false
                                     IMPORTING ev_rejected = rejected eo_msg_buffer = messages ).
    ENDIF.
    raise_role_errors( messages ).
    IF rejected = abap_true.
      RAISE EXCEPTION NEW zcx_aib_tool( message = `the authorizations were rejected.` ).
    ENDIF.
    cl_pfcg_role_factory=>cleanup( ).
  ENDMETHOD.

  METHOD generate_profile.
    DATA return TYPE bapirettab.
    CALL FUNCTION 'SUPRN_PROFILE_BATCH'
      EXPORTING
        act_objid          = CONV agr_name( role-name )
        read_auths_from_db = 'X'
        no_usr_upd         = 'X' " a new role has no users
      IMPORTING
        return             = return
      EXCEPTIONS
        OTHERS             = 1.
    DATA(failed) = xsdbool( sy-subrc <> 0 ).
    raise_errors( messages = return prefix = `no profile: ` ).
    IF failed = abap_true.
      RAISE EXCEPTION NEW zcx_aib_tool( message = `no profile, the SAP function gave no reason.` ).
    ENDIF.
  ENDMETHOD.

  METHOD zif_aib_user_admin_api~create_user.
    DATA return TYPE bapirettab.
    DATA(logon) = VALUE bapilogond( gltgv = sy-datum gltgb = user-valid_to ustyp = user-type ).
    IF user-password_type = zif_aib_user_admin_api=>password_type-productive.
      check_productive_allowed( ).
    ENDIF.
    IF user-password_type = zif_aib_user_admin_api=>password_type-none.
      logon-codvn = 'X'. " password deactivated. No logon until an administrator sets one.
    ELSE.
      password = generate_password( ).
    ENDIF.
    CALL FUNCTION 'BAPI_USER_CREATE1'
      EXPORTING
        username  = CONV bapibname-bapibname( user-name )
        logondata = logon
        password  = VALUE bapipwd( bapipwd = password )
        address   = VALUE bapiaddr3( lastname = user-last_name )
        " The password counts as chosen by the user. Only works for a new user.
        self_register = CONV bapiflag-bapiflag( COND #(
          WHEN user-password_type = zif_aib_user_admin_api=>password_type-productive THEN 'X' ) )
      TABLES
        return    = return.
    raise_errors( messages = return prefix = `User not created: ` ).
    IF zif_aib_user_admin_api~user_exists( |{ user-name }| ) = abap_false.
      RAISE EXCEPTION NEW zcx_aib_tool( message = `User not created, the SAP function gave no reason.` ).
    ENDIF.

    " The user is committed now. Whatever fails below must not leave a user without roles behind.
    TRY.
        check_password( user ).
        assign_roles( user ).
        check_assignment( user ).
      CATCH cx_root INTO DATA(error).
        DATA(reason) = error->get_text( ).
        IF delete_new_user( user-name ) = abap_false.
          reason = |{ reason } The user { user-name } remains without all roles, delete it in SU01.|.
        ENDIF.
        RAISE EXCEPTION NEW zcx_aib_tool( message = |User not created: { reason }| previous = error ).
    ENDTRY.
  ENDMETHOD.

  METHOD check_productive_allowed.
    AUTHORITY-CHECK OBJECT 'S_USER_GRP'
      ID 'CLASS' DUMMY
      ID 'ACTVT' FIELD 'PP'.
    IF sy-subrc <> 0.
      RAISE EXCEPTION NEW zcx_aib_tool(
        message = `User not created: you may not set productive passwords (S_USER_GRP, activity PP).` ).
    ENDIF.
  ENDMETHOD.

  METHOD generate_password.
    " Follows the password rules of the system
    CALL FUNCTION 'RSEC_GENERATE_PASSWORD'
      EXPORTING
        output_length = 20
      IMPORTING
        output        = result
      EXCEPTIONS
        OTHERS        = 1.
    IF sy-subrc <> 0 OR result IS INITIAL.
      RAISE EXCEPTION NEW zcx_aib_tool( message = `User not created: the system generated no password.` ).
    ENDIF.
  ENDMETHOD.

  METHOD check_password.
    IF user-password_type = zif_aib_user_admin_api=>password_type-none.
      RETURN.
    ENDIF.
    DATA user_name TYPE usr02-bname.
    user_name = user-name.
    " LTIME is only filled for a password that need not be changed
    SELECT SINGLE codvn, ltime FROM usr02 WHERE bname = @user_name INTO @DATA(saved).
    IF saved-codvn IS INITIAL OR saved-codvn = 'X'.
      RAISE EXCEPTION NEW zcx_aib_tool( message = `the password was not saved.` ).
    ENDIF.
    IF xsdbool( saved-ltime IS NOT INITIAL )
        <> xsdbool( user-password_type = zif_aib_user_admin_api=>password_type-productive ).
      RAISE EXCEPTION NEW zcx_aib_tool( message = `the password has the wrong status.` ).
    ENDIF.
  ENDMETHOD.

  METHOD assign_roles.
    " Exactly this type: the function passes the table on to a FORM and any other table key ends in an exception
    DATA assignments TYPE suid_tt_bapiagr.
    LOOP AT user-roles INTO DATA(name).
      APPEND VALUE #( agr_name = name from_dat = sy-datum to_dat = user-valid_to ) TO assignments.
    ENDLOOP.
    save_assignments( user_name = user-name assignments = assignments ).
  ENDMETHOD.

  METHOD save_assignments.
    DATA return TYPE bapirettab.
    DATA(activity_groups) = assignments. " a TABLES parameter must be changeable
    CALL FUNCTION 'BAPI_USER_ACTGROUPS_ASSIGN'
      EXPORTING
        username       = CONV bapibname-bapibname( user_name )
      TABLES
        activitygroups = activity_groups
        return         = return.
    " A warning means that roles are missing
    LOOP AT return ASSIGNING FIELD-SYMBOL(<message>) WHERE type = 'W'.
      <message>-type = 'E'.
    ENDLOOP.
    raise_errors( messages = return prefix = `roles not assigned: ` ).
  ENDMETHOD.

  METHOD check_assignment.
    DATA role_name TYPE agr_users-agr_name.
    DATA user_name TYPE agr_users-uname.
    user_name = user-name.
    LOOP AT user-roles INTO DATA(name).
      role_name = name.
      SELECT SINGLE @abap_true FROM agr_users
        WHERE agr_name = @role_name AND uname = @user_name INTO @DATA(assigned).
      IF sy-subrc <> 0.
        RAISE EXCEPTION NEW zcx_aib_tool( message = |role { name } not assigned, the SAP function gave no reason.| ).
      ENDIF.
      " The function assigns the profiles too, unless the customizing AUTO_USERCOMPARE switches that off
      SELECT SINGLE @abap_true FROM agr_1016 AS role
        INNER JOIN ust04 AS assignment ON assignment~profile = role~profile
        WHERE role~agr_name = @role_name AND assignment~bname = @user_name INTO @assigned.
      IF sy-subrc <> 0.
        RAISE EXCEPTION NEW zcx_aib_tool( message = |the profile of role { name } is missing in the user.| ).
      ENDIF.
    ENDLOOP.
  ENDMETHOD.

  METHOD delete_new_user.
    TRY.
        zif_aib_user_admin_api~delete_user( |{ name }| ).
        result = abap_true.
      CATCH zcx_aib_tool.
        result = abap_false. " the caller reports the first error
    ENDTRY.
  ENDMETHOD.

  METHOD zif_aib_user_admin_api~delete_user.
    DATA return TYPE bapirettab.
    CALL FUNCTION 'BAPI_USER_DELETE'
      EXPORTING
        username = CONV bapibname-bapibname( name )
      TABLES
        return   = return.
    IF zif_aib_user_admin_api~user_exists( name ) = abap_false.
      RETURN.
    ENDIF.
    raise_errors( messages = return prefix = `User not deleted: ` ).
    RAISE EXCEPTION NEW zcx_aib_tool( message = `User not deleted, the SAP function gave no reason.` ).
  ENDMETHOD.

  METHOD raise_role_errors.
    DATA errors TYPE bapirettab.
    LOOP AT messages->get_messages( ) INTO DATA(message) WHERE msgty = 'E' OR msgty = 'A'.
      MESSAGE ID message-msgid TYPE 'E' NUMBER message-msgno
        WITH message-msgv1 message-msgv2 message-msgv3 message-msgv4 INTO DATA(text).
      APPEND VALUE #( type = 'E' message = text ) TO errors.
    ENDLOOP.
    raise_errors( errors ).
  ENDMETHOD.

  METHOD raise_errors.
    DATA texts TYPE string_table.
    LOOP AT messages INTO DATA(message) WHERE type = 'E' OR type = 'A'.
      APPEND |{ message-message }| TO texts.
    ENDLOOP.
    IF texts IS NOT INITIAL.
      RAISE EXCEPTION NEW zcx_aib_tool( message = prefix && concat_lines_of( table = texts sep = ` ` ) ).
    ENDIF.
  ENDMETHOD.
ENDCLASS.
