# 0006: compose.yaml at repo root; all file operations via docker exec

- **Date:** 2026-12-15
- **Status:** Superseded by 0018 (2026-12-16)
- **Decided by:** agent

## Context
- The plan had `docker/compose.yaml`. Docker Compose reads `.env` from the project directory, and running `docker compose up -d` from the repo root is simpler for Rabii, Yahya and the demo.
- The bind-mounted files in `oradata/` are owned by the container's `oracle` user (uid 54321, mode 750). The host user cannot read them without sudo.
- The full `gvenzl/oracle-xe:21` image has no Docker `HEALTHCHECK`.

## Decision
- `compose.yaml` lives at the repo root; settings come from `.env` (template `.env.example`).
- Every copy, delete or restore of data files is run inside the container (`docker exec oracle-agence ...`), writing to `/backups` (bind mount `./backups`). No sudo is needed on the host.
- `scripts/shell/env.sh` provides `attendre_base`, which waits until `V$DATABASE` and all `V$PDBS` are READ WRITE.

## Alternatives considered
- `sudo chown` / running scripts as root on the host: needs sudo for every demo step and differs between machines.
- `user:` override in compose: the gvenzl image expects uid 54321.

## Consequences
Shell scripts call `docker exec`. Paths in SQL/RMAN scripts are container paths (`/opt/oracle/oradata`, `/backups`).
