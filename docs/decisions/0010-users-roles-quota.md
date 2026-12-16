# 0010: Nested roles, profile choices, 20 MB developer quota

- **Date:** 2026-12-15
- **Status:** Accepted — partly superseded by 0018 (2026-12-16)
- **Decided by:** agent

## Decision
- Three nested roles: `ROLE_AGENCE_LECTURE` ⊂ `ROLE_AGENCE_DEV` ⊂ `ROLE_AGENCE_ADMIN`. Accounts only receive a role; object grants are given to roles by looping over `AGENCE_APP` tables.
- The admin gets `ORA12C_STRONG_VERIFY_FUNCTION` and 3 failed logins; dev and read-only get `ORA12C_VERIFY_FUNCTION` and 5. The read-only account is limited to 1 session.
- The developer quota is **20 MB** instead of the 100 MB in the first plan, so the test can actually hit the quota (30 MB insert) quickly and without using much disk.
- Nobody can write to `RESERVATIONS_AUDIT` directly: it is filled only by the phase 3 trigger.
- Re-running the user script keeps existing passwords, because profiles forbid password reuse (ORA-28007).
- Tests use a throwaway account for the lockout test so the real accounts never get locked.

## Consequences
Re-running phase 1 drops the tables and their grants: re-run `03_creer_utilisateurs.sh` afterwards. Phase 3 must grant `EXECUTE` on the PL/SQL package to the roles.
