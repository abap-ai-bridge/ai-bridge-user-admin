# ABAP AI Bridge: User Administration

Tools for creating, assigning and deleting test users and roles from an AI client. They run on the [tool base](https://github.com/abap-ai-bridge/ai-bridge-base) and are called through the [MCP server](https://github.com/abap-ai-bridge/ai-bridge-mcp).

**Not for production.** The package is made for prototyping in development and test systems. In a client with the role *Production* the tools refuse to work.

**Status:** limits and tools are tested with a double. Creating and deleting real roles and users and assigning a role have worked on ABAP Platform 2023. All repositories: [overview](https://github.com/abap-ai-bridge/ai-bridge-base#repositories).

| Tool | What it does | `SOURCE` in `ZAIB_TOOL` | Local class |
| --- | --- | --- | --- |
| `user_admin_create_role` | creates a role `ZAIB_GEN_*` with generated profile | `CREATE_ROLE` | `lcl_create_role` |
| `user_admin_create_user` | creates a user `ZAIB_*` with existing roles `ZAIB_GEN_*`, on request with a generated password | `CREATE_USER` | `lcl_create_user` |
| `user_admin_assign_role` | adds one existing role `ZAIB_GEN_*` to an existing user `ZAIB_*` | `ASSIGN_ROLE` | `lcl_assign_role` |
| `user_admin_delete_user` | deletes one user `ZAIB_*` | `DELETE_USER` | `lcl_delete_user` |
| `user_admin_delete_role` | deletes one role `ZAIB_GEN_*` that has no users any more | `DELETE_ROLE` | `lcl_delete_role` |

The local classes are in `ZCL_AIB_USER_ADMIN_TOOLS`, which is `CLASS_NAME` of all five. In ADT open it and choose the tab *Local Types*. It inherits from `ZCL_AIB_TOOLSET`, the local classes from `ZCL_AIB_TOOL`, so each of them has only `DEFINE` (input, output and texts) and `RUN`. [A tool with its own code](https://github.com/abap-ai-bridge/ai-bridge-mcp/blob/main/docs/tool-with-own-code.md) explains the structure with a smaller example.

## Limits

They are in `ZCL_AIB_USER_ADMIN_RULES`, no configuration and no authorization widens them.

- Existing roles are never changed, only deleted.
- An existing user can get one more role per call. The other roles stay, nothing else in the user changes, and no tool takes a role away. Nobody assigns a role to their own user.
- The added role ends after 30 days, at most 90, and never later than the user. A user with roles from a composite role or from HR is refused.
- The assigning tools accept every role `ZAIB_GEN_*`, also one that somebody created by hand. They do not check what is in it.
- Deleting needs exactly one full name per call, no wildcards. It cannot be undone.
- Nobody deletes their own user, and a role that still has users stays.
- The delete tools accept every user `ZAIB_*` and every role `ZAIB_GEN_*`, also one that somebody created by hand.
- A role gets the start of the HTTP service `ZAIB_MCP` and authorization objects `ZAIB_*`, only with activity 03, only single values, no `*`, and never the toolset `USER_ADMIN`.
- Exception to run processes: `ZAIB_PROC` gets only activity 16, with full process names. Runs of such a process can cost money at the provider of the language model.
- Exception for users of the maintenance app: activity 02 for `ZAIB_ACC` (access points), `ZAIB_CONN` (connections) and `ZAIB_TOOL` (toolsets), and 03, 05 and 95 for `ZAIB_LOCK` (display, lock, unlock). Only full names, so nobody maintains everything, and never a name that starts with `USER_ADMIN`. Such a user really changes the named objects.
- Without `passwordType` a new user has no password and cannot log on until an administrator sets one in `SU01`.
- `passwordType` `initial` or `productive` lets the system generate a password by its own rules. An initial one must be changed at the first logon, a productive one works at once, for example for automatic browser tests. Nobody can choose the password, and no tool changes the password of an existing user.
- The generated password is only in the answer. `ZAIB_AUDIT` does not store it, but the AI client and its model see it, and it can stay in the chat history. Use it only for test users.
- A user is valid for 30 days, at most 90.

The caller needs `ZAIB_TOOL` for toolset `USER_ADMIN` with activity 03, 01 to create and assign and 06 to delete, and the usual SAP authorizations for users and roles, for a productive password also `S_USER_GRP` with activity `PP`. Every call is in `ZAIB_AUDIT`.

The SAP functions for roles and users commit on their own. If a role fails half way, the tool deletes the role it has just created, which needs the authorization to delete roles. If it cannot, the error text says so. The same applies to a user whose roles or profiles are not completely assigned: the tool deletes the user it has just created, which needs the authorization to delete users.

## Installation

1. Install the tool base and the MCP server. The tool base needs the classes `ZCL_AIB_TOOLSET` and `ZCL_AIB_TOOL`, so update it before this repository.
2. Create the package `ZAIB_USER_ADMIN` below `ZAIB` with language version **Standard** and pull this repository with abapGit. `ZCL_AIB_USER_ADMIN_SAP` uses functions that are not released for ABAP Cloud.
3. Start `ZCL_AIB_USER_ADMIN_SETUP` with F9. It writes the access point `USER_ADMIN` with all tools and touches no user and no role. Start it again after an update that brings new tools.

**Update from a version with one class per tool:** start `ZCL_AIB_USER_ADMIN_SETUP` right after the pull. Until then the tools still point to `ZCL_AIB_USER_ADMIN_ROLE`, `_USER`, `_DEL_ROLE` and `_DEL_USER`. Afterwards these four classes can be deleted.

The address is `https://<host>:<port>/sap/bc/http/sap/zaib_mcp/user_admin`. Requests for the VS Code extension REST Client are in `test/user-admin.http`.

## Checks

`npm ci`, then `npm test`. `AIB_BASE=<folder>` uses a local copy of the tool base.

`npm run live` checks a running system with `test/user-admin.http` and `test/.env`. It needs a copy of [ai-bridge-mcp](https://github.com/abap-ai-bridge/ai-bridge-mcp) in the folder next to this one.

- `npm run live` only reads the list of tools.
- `npm run live -- --write` also creates role `ZAIB_GEN_DELETE_ME` and user `ZAIB_DELME`, checks the limits and deletes both again. If one of them exists before, the run does not touch it. Wait a minute between two runs, the access point allows 10 calls per minute.
