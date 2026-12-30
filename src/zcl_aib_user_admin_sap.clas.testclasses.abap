CLASS ltcl_sap_calls DEFINITION DEFERRED.
CLASS zcl_aib_user_admin_sap DEFINITION LOCAL FRIENDS ltcl_sap_calls.
"! Calls the SAP function for a user that does not exist. It changes nothing, but the test finds
"! parameters that do not fit, which no test double can find.
CLASS ltcl_sap_calls DEFINITION FINAL FOR TESTING DURATION SHORT RISK LEVEL HARMLESS.
  PRIVATE SECTION.
    CONSTANTS unknown_user TYPE zif_aib_user_admin_api=>ty_user-name VALUE 'ZAIB_NO_USER'.
    METHODS assign_to_unknown_user FOR TESTING.
ENDCLASS.
CLASS ltcl_sap_calls IMPLEMENTATION.
  METHOD assign_to_unknown_user.
    DATA(cut) = NEW zcl_aib_user_admin_sap( ).
    IF cut->zif_aib_user_admin_api~user_exists( |{ unknown_user }| ) = abap_true.
      cl_abap_unit_assert=>fail( 'The user of this test must not exist' ).
    ENDIF.
    TRY.
        cut->assign_roles( VALUE #( name = unknown_user valid_to = sy-datum roles = VALUE #( ( `ZAIB_GEN_NONE` ) ) ) ).
        cl_abap_unit_assert=>fail( 'Error message expected' ).
      CATCH zcx_aib_tool INTO DATA(error).
        cl_abap_unit_assert=>assert_true( xsdbool( error->get_text( ) CS unknown_user ) ).
    ENDTRY.
  ENDMETHOD.
ENDCLASS.
