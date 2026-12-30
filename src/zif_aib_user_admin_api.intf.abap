"! Internal: access to users and roles of the SAP system, replaced in tests
INTERFACE zif_aib_user_admin_api PUBLIC.
  TYPES:
    BEGIN OF ty_value,
      auth_no TYPE i,                " rows with the same number form one authorization
      object  TYPE c LENGTH 10,
      field   TYPE c LENGTH 10,
      value   TYPE c LENGTH 40,
    END OF ty_value,
    tt_value TYPE STANDARD TABLE OF ty_value WITH EMPTY KEY,
    tt_field TYPE STANDARD TABLE OF string WITH EMPTY KEY,
    BEGIN OF ty_role,
      name        TYPE c LENGTH 30,
      description TYPE c LENGTH 80,
      values      TYPE tt_value,
    END OF ty_role,
    tt_role_name TYPE STANDARD TABLE OF string WITH EMPTY KEY,
    BEGIN OF ty_user,
      name      TYPE c LENGTH 12,
      last_name TYPE c LENGTH 40,
      type      TYPE c LENGTH 1,
      valid_to  TYPE d,
      roles     TYPE tt_role_name,
    END OF ty_user.
  METHODS is_productive
    RETURNING VALUE(result) TYPE abap_bool.
  "! Fields of an authorization object, empty if it does not exist
  METHODS get_fields
    IMPORTING object        TYPE string
    RETURNING VALUE(result) TYPE tt_field.
  METHODS role_exists
    IMPORTING name          TYPE string
    RETURNING VALUE(result) TYPE abap_bool.
  METHODS user_exists
    IMPORTING name          TYPE string
    RETURNING VALUE(result) TYPE abap_bool.
  "! Users with this role, also with an expired assignment
  METHODS get_role_users
    IMPORTING name          TYPE string
    RETURNING VALUE(result) TYPE tt_role_name.
  METHODS delete_role
    IMPORTING name TYPE string
    RAISING   zcx_aib_tool.
  METHODS delete_user
    IMPORTING name TYPE string
    RAISING   zcx_aib_tool.
  "! New role with generated profile
  METHODS create_role
    IMPORTING role TYPE ty_role
    RAISING   zcx_aib_tool.
  "! New user without password
  METHODS create_user
    IMPORTING user TYPE ty_user
    RAISING   zcx_aib_tool.
ENDINTERFACE.
