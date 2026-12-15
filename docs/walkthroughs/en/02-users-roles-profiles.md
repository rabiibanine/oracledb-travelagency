# Walkthrough 02: Users, roles, profiles and quotas (phase 2)

> French version: [`../fr/02-utilisateurs-roles-profils.md`](../fr/02-utilisateurs-roles-profils.md)
> Covers the mandatory item: *"create 3 user profiles (administrator, developer, read-only) with roles, quotas, a password profile and suitable privileges"*.

---

## 1. The three building blocks

| Concept | What it controls | Where |
|---|---|---|
| **Profile** | Password rules (failed logins, lifetime, reuse, complexity) and resource limits (sessions, idle time, connect time) | `10_creer_profils.sql` |
| **Role** | A named bundle of privileges. People get a role, never privileges directly. | `11_creer_roles.sql` |
| **Quota** | How much space a user may use in a tablespace | `12_creer_utilisateurs.sql` |

```
ROLE_AGENCE_ADMIN ── user/role/profile management, dictionary (V$..., DBA_...)
   └─ ROLE_AGENCE_DEV ── INSERT/UPDATE/DELETE on business tables, CREATE TABLE/VIEW/PROCEDURE/...
        └─ ROLE_AGENCE_LECTURE ── CREATE SESSION + SELECT on all AGENCE_APP tables
```

Each role contains the one below it, so a change to the read-only rights automatically applies to developers and admins.

---

## 2. The accounts

| Account | Role | Profile | Quota on `TS_AGENCE` |
|---|---|---|---|
| `AGENCE_ADMIN` | `ROLE_AGENCE_ADMIN` (+ can give the DEV and LECTURE roles to others) | `PROF_ADMIN` | unlimited |
| `AGENCE_DEV` | `ROLE_AGENCE_DEV` | `PROF_DEV` | 20 MB |
| `AGENCE_LECTEUR` | `ROLE_AGENCE_LECTURE` | `PROF_LECTURE` | none |

### Profile details

| Limit | PROF_ADMIN | PROF_DEV | PROF_LECTURE |
|---|---|---|---|
| `FAILED_LOGIN_ATTEMPTS` (then locked 1 h) | 3 | 5 | 5 |
| `PASSWORD_LIFE_TIME` (days) | 60 | 90 | 180 |
| `PASSWORD_GRACE_TIME` (days) | 7 | 7 | default |
| Reuse (`PASSWORD_REUSE_MAX` / `_TIME`) | 5 changes / 365 days | 3 / 180 days | default |
| Complexity function | `ORA12C_STRONG_VERIFY_FUNCTION` (≥ 9 chars, 2 upper, 2 lower, 2 digits, 2 special) | `ORA12C_VERIFY_FUNCTION` (≥ 8 chars, a letter and a digit) | `ORA12C_VERIFY_FUNCTION` |
| `SESSIONS_PER_USER` | 3 | 2 | 1 |
| `IDLE_TIME` (min) | 60 | 30 | 15 |
| `CONNECT_TIME` (min) | unlimited | unlimited | 240 |

Resource limits only apply when the instance parameter `RESOURCE_LIMIT = TRUE` (default since 12.2; the script sets it anyway).

### Things worth explaining
- The audit table `RESERVATIONS_AUDIT` is **read-only for everyone**, developers included: only the phase 3 trigger writes to it.
- Passwords come from `.env` (`AGENCE_ADMIN_PASSWORD`, ...). They are checked by the complexity function **at creation**, because the profile is set in the `CREATE USER` itself.
- Re-running the script does not set the password again: profiles forbid reusing a password (`ORA-28007`).
- Object grants are given in a loop over the tables of `AGENCE_APP`, so a new table is covered by re-running the script.
- Users must prefix tables with the schema: `SELECT * FROM agence_app.clients`.

---

## 3. Run it

```bash
./scripts/shell/00_preparer_hote.sh       # adds the new password variables to your existing .env
./scripts/shell/03_creer_utilisateurs.sh  # profiles, roles, accounts + summary
./scripts/shell/04_tester_securite.sh     # 17 automated tests
```

Expected summary:

```
USERNAME        PROFILE       ACCOUNT_STATUS  GRANTED_ROLE         QUOTA
AGENCE_ADMIN    PROF_ADMIN    OPEN            ROLE_AGENCE_ADMIN    ILLIMITÉ
AGENCE_DEV      PROF_DEV      OPEN            ROLE_AGENCE_DEV      20 Mo
AGENCE_LECTEUR  PROF_LECTURE  OPEN            ROLE_AGENCE_LECTURE  aucun
```

⚠️ If you re-run phase 1 (`02_creer_schema_agence.sh`), the tables are recreated and lose their grants: re-run `03_creer_utilisateurs.sh` afterwards.

### Connecting as one of the accounts

```bash
docker exec -it oracle-agence sqlplus agence_lecteur@//localhost:1521/agence_pdb
```

or from DBeaver / SQL Developer on the host: host `localhost`, port `1521`, **service name** `agence_pdb`.

---

## 4. The tests (`04_tester_securite.sh`)

Each test connects as a given account, runs some SQL, and compares the Oracle error it gets with the expected one.

| # | Account | Test | Expected |
|---|---|---|---|
| 1 | lecteur | `SELECT` on bookings | OK |
| 2 | lecteur | `INSERT` into destinations | `ORA-01031` insufficient privileges |
| 3 | lecteur | `CREATE TABLE` | `ORA-01031` |
| 4 | lecteur | 2nd session while one is open | `ORA-02391` exceeded simultaneous SESSIONS_PER_USER limit |
| 5 | dev | `INSERT` into clients (then rolled back) | OK |
| 6 | dev | `DELETE` from the audit table | `ORA-01031` |
| 7 | dev | `CREATE USER` | `ORA-01031` |
| 8 | dev | `CREATE TABLE` in own schema | OK |
| 9 | dev | insert 30 MB with a 20 MB quota | `ORA-01536` space quota exceeded |
| 10 | dev | drop the test table | OK |
| 11 | admin | query `V$DATAFILE` | OK |
| 12 | admin | create a user, grant a role, drop the user | OK |
| 13 | SYSDBA | create a user with password `abc` | `ORA-28003` password verification failed |
| 14-16 | throwaway user | 3 wrong passwords | `ORA-01017` invalid username/password |
| 17 | throwaway user | correct password after 3 failures | `ORA-28000` account is locked |

The lockout test uses a temporary account (`TEST_VERROU`, dropped afterwards) so the real accounts never get locked. Running the tests leaves nothing behind.

---

## 5. Pitfalls we hit

- **DBMS_OUTPUT disappeared after `ALTER SESSION SET CONTAINER`.** The output buffer is per container, so `SET SERVEROUTPUT ON` must be repeated after switching. All scripts (phases 0 and 1 too) were fixed.
- **SQL*Plus needs one statement per line.** `INSERT ...; ROLLBACK;` on a single line gives `ORA-00933`.
- **`ORA12C_VERIFY_FUNCTION` rejects a password that contains the user name**, case-insensitive (`Temp_Test2026` for user `TEMP_TEST`).

---

## 6. Questions to be ready for (defence)

- *Why give privileges to roles instead of users?* One place to change rights for everyone with the same job; easy to audit (`DBA_ROLE_PRIVS`).
- *Why can't the developer write to the audit table?* An audit log that its users can edit proves nothing.
- *What is the difference between a profile and a role?* A profile limits *how* an account connects and its password; a role says *what* it is allowed to do.
- *Why does a read-only user need no quota?* Quotas are only for storing data in a tablespace; reading needs none.
- *What does `WITH ADMIN OPTION` do?* It lets the admin give these roles to other accounts.

---

## 7. Next phase

Phase 3: PL/SQL automation (functions, procedures, triggers, cursors) in a package `PKG_AGENCE`.
