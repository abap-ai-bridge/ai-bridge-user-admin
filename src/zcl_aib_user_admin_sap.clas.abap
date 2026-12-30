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
      CATCH zcx_aib_tool cx_pfcg_role INTO DATA(error).
        DATA(reason) = error->get_text( ).
        IF delete_new_role( role-name ) = abap_false.
          reason = |{ reason } The incomplete role { role-name } remains, delete it in PFCG.|.
        ENDIF.
        RAISE EXCEPTION NEW zcx_aib_tool( message = |Role not created: { reason }| previous = error ).
    ENDTRY.
  ENDMETHOD.

  METHOD delete_new_role.
    cl_pfcg_role_factory=>cleanup( ). " releases the lock
    CALL FUNCTION 'PRGN_ACTIVITY_GROUP_DELETE'
      EXPORTING
        activity_group = CONV agr_name( name )
        show_dialog    = space
      EXCEPTIONS
        OTHERS         = 0. " the check below decides
    result = xsdbool( zif_aib_user_admin_api~role_exists( |{ name }| ) = abap_false ).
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
    DATA assignments TYPE STANDARD TABLE OF bapiagr WITH EMPTY KEY.
    DATA(today) = sy-datum.
    " CODVN X: password deactivated. No logon until an administrator sets one.
    DATA(logon) = VALUE bapilogond( gltgv = today gltgb = user-valid_to ustyp = user-type codvn = 'X' ).
    CALL FUNCTION 'BAPI_USER_CREATE1'
      EXPORTING
        username  = CONV bapibname-bapibname( user-name )
        logondata = logon
        password  = VALUE bapipwd( )
        address   = VALUE bapiaddr3( lastname = user-last_name )
      TABLES
        return    = return.
    raise_errors( messages = return prefix = `User not created: ` ).
    IF zif_aib_user_admin_api~user_exists( |{ user-name }| ) = abap_false.
      RAISE EXCEPTION NEW zcx_aib_tool( message = `User not created, the SAP function gave no reason.` ).
    ENDIF.

    assignments = VALUE #( FOR name IN user-roles
                           ( agr_name = name from_dat = today to_dat = user-valid_to ) ).
    CLEAR return.
    CALL FUNCTION 'BAPI_USER_ACTGROUPS_ASSIGN'
      EXPORTING
        username       = CONV bapibname-bapibname( user-name )
      TABLES
        activitygroups = assignments
        return         = return.
    " A warning means that roles are missing
    LOOP AT return ASSIGNING FIELD-SYMBOL(<message>) WHERE type = 'W'.
      <message>-type = 'E'.
    ENDLOOP.
    raise_errors( messages = return prefix = `User created, but not all roles are assigned: ` ).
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
