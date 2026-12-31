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
    ty_password_type TYPE c LENGTH 1,
    ty_password TYPE c LENGTH 40,
    BEGIN OF ty_user,
      name      TYPE c LENGTH 12,
      last_name TYPE c LENGTH 40,
      type      TYPE c LENGTH 1,
      valid_to  TYPE d,
      roles     TYPE tt_role_name,
      password_type TYPE ty_password_type,
    END OF ty_user,
    BEGIN OF ty_assignment,
      role       TYPE c LENGTH 30,
      valid_from TYPE d,
      valid_to   TYPE d,
      indirect   TYPE abap_bool,     " from a composite role or from HR
    END OF ty_assignment,
    tt_assignment TYPE STANDARD TABLE OF ty_assignment WITH EMPTY KEY,
    BEGIN OF ty_new_assignment,
      user     TYPE c LENGTH 12,
      role     TYPE c LENGTH 30,
      valid_to TYPE d,
    END OF ty_new_assignment.
  CONSTANTS:
    BEGIN OF password_type,
      none       TYPE ty_password_type VALUE ' ', " no logon with a password
      initial    TYPE ty_password_type VALUE 'I', " must be changed at the first logon
      productive TYPE ty_password_type VALUE 'P', " can be used at once, for automatic tests
    END OF password_type.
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
  "! Last day of the user, initial if there is no end
  METHODS get_user_end
    IMPORTING name          TYPE string
    RETURNING VALUE(result) TYPE d.
  "! Roles of the user, also expired assignments
  METHODS get_assignments
    IMPORTING name          TYPE string
    RETURNING VALUE(result) TYPE tt_assignment.
  "! Adds one role from today on, all other roles of the user stay
  METHODS assign_role
    IMPORTING assignment TYPE ty_new_assignment
    RAISING   zcx_aib_tool.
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
  "! New user. The system generates the password, nobody can choose one
  "! @parameter password | only here, it is stored nowhere. Empty without password
  METHODS create_user
    IMPORTING user            TYPE ty_user
    RETURNING VALUE(password) TYPE ty_password
    RAISING   zcx_aib_tool.
ENDINTERFACE.
