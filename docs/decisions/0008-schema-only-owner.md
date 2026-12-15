# 0008: AGENCE_APP is a schema-only account (NO AUTHENTICATION)

- **Date:** 2026-12-15
- **Status:** Accepted
- **Decided by:** agent

## Context
The application tables need an owner. Phase 2 creates three named accounts (admin, dev, read-only). If the owner could log in, anyone with its password would bypass the roles and quotas of phase 2.

## Decision
`AGENCE_APP` is created with `NO AUTHENTICATION` (Oracle 18c+): it owns the objects but nobody can connect as it. Objects are created by SYSDBA with `ALTER SESSION SET CURRENT_SCHEMA = AGENCE_APP`. It gets direct grants (`CREATE TABLE/SEQUENCE/VIEW/PROCEDURE/TRIGGER/JOB`) because definer-rights procedures and triggers ignore roles.

## Alternatives considered
- Owner with a password, used by the developer: simpler, but mixes "owner" and "person" and weakens the phase 2 security model.
- Objects owned by the admin user: same problem, and dropping that user would drop the application.

## Consequences
Good talking point for the report (least privilege). Phase 2 grants object privileges on `AGENCE_APP.*` to roles; developers work through those grants.
