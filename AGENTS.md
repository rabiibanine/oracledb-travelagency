# AGENTS.md: oracledb-travelagency

Brief for any AI agent (Claude Code, Codex, etc.) or human working in this repo.
`CLAUDE.md` only imports this file, so **edit this file, not CLAUDE.md**.

## Project
- School end-of-module project, module **"Administration des bases de données"** (Oracle).
- Team: **Rabii** (GitHub `rabiibanine`) and **Yahya**.
- Subject: **Sujet 6, Agence de voyages**. The original brief is in `docs/sujet/` (images, in French).
- The full plan is in **`docs/PLAN.md`**. Read it before starting work.

### Requirements (summary)
Mandatory: a dedicated PDB with ≥4 tables and ≥1 000 script-generated rows; 3 user profiles (admin, dev, read-only) with roles, quotas, password profile and privileges; PL/SQL automation (functions, procedures, triggers, cursors); cold + hot backups, manual then RMAN; a NOARCHIVELOG restore and a complete ARCHIVELOG restore with data verification; an explanation of the failure-handling approach.
Specific: two PDBs (`AGENCE_PDB` and `SERVICE_PDB`); continuous queries on `SERVICE_PDB`; lose the `AGENCE_PDB` files while `SERVICE_PDB` stays open; restore **only** `AGENCE_PDB`, manually and then with RMAN (`BACKUP/RESTORE/RECOVER PLUGGABLE DATABASE`).
Deliverables: a 10-15 page report, commented scripts (SQL, RMAN, shell), and a 10-15 min defence with a demo.

## Environment
- Oracle **21c XE** in Docker, image **`gvenzl/oracle-xe:21` (full)**. Do **not** use `21-slim`, which has no `rman`.
- CDB `XE`, PDBs `AGENCE_PDB` and `SERVICE_PDB`. Data files and backups live in Docker named volumes (`oradata`, `backups`); `./scripts` is mounted read-only at `/scripts` (decision 0018).
- Everything runs **inside the container** as user `oracle`: `docker exec -it oracle-agence bash`, then `sqlplus / as sysdba @/scripts/NN_x.sql`, `rman target / @/scripts/NN_x.rman` or `/scripts/NN_x.sh`. After a fresh `docker compose up -d`, run once: `docker exec -u root oracle-agence chown oracle:oinstall /backups`.
- Host (Rabii): Arch Linux, ~5 GB RAM, disk space is limited. Check `df -h` before creating large backups.

## Conventions
- **Keep it simple (decision 0018):** one flat `scripts/` folder, numbered in execution order (`0x` build, `1x` tools, `2x` NOARCHIVELOG phase, `3x` ARCHIVELOG phase); the extension says which tool runs it (`.sql` SQL*Plus, `.rman` RMAN, `.sh` bash only for file copies/deletes and the workload loop). No wrapper scripts, helper libraries or hidden abstractions: a reader must see the real Oracle commands.
- Every script starts with a header comment: purpose, how to run it, prerequisites, expected result. Comment important lines.
- Shell scripts: `bash`, `set -euo pipefail` (only `set -u` when the script must carry on after an expected error, e.g. reaching `END BACKUP` or showing ORA-01157), Oracle commands in visible heredocs (`sqlplus -s / as sysdba <<'EOF'`).
- SQL*Plus pitfall: never put `-- comment` after `;` on the same line (the statement is then silently merged with the next one).
- SQL scripts must be re-runnable where reasonable (drop-if-exists or clear guards).
- Never commit data files, backups, archived logs or passwords. Demo passwords are written in the scripts and `compose.yaml` and documented as demo-only.
- **Language: French** for the report, script comments and script output messages (decision 0004). Agent ↔ Rabii chat can stay in English.
- Report: **LaTeX** (XeLaTeX/LuaLaTeX + `fontspec`), titles in **Plus Jakarta Sans**, body text in **Inter**, sources in `report/` (decision 0004).

## Decision and change tracking (required)
This repo keeps its own history of **why** things were done, so a new session can pick up without asking again.

1. **`docs/decisions/NNNN-short-title.md`**: one file per decision (lightweight ADR). Use `docs/decisions/0000-template.md`. Write one whenever you choose between alternatives (tooling, naming, schema design, backup strategy, deviation from the plan), or when Rabii or Yahya decides something. Never rewrite an accepted decision; add a new one that supersedes it and set the old one's status to `Superseded by NNNN`.
2. **`CHANGELOG.md`**: dated entries (newest first) of what changed in the repo, grouped by date. Add an entry in the same commit as the change.
3. **`docs/PLAN.md`**: keep it current. When a `[GUESS]` is confirmed or refuted, update it and link the decision.
4. **`docs/walkthroughs/{en,fr}/guide.md`**: one step-by-step guide per language (same content) covering the whole project, so Rabii and Yahya can go through it together: concepts, each script, how to run it, expected output, pitfalls, likely defence questions. Update both when a script changes. `docs/sortie_reference.txt` holds a recorded full run; `docs/soutenance.md` is the defence run sheet.

Before starting work: read `docs/PLAN.md`, the list in `docs/decisions/`, and the top of `CHANGELOG.md`.
Before finishing work: update the changelog, add decisions if any were made, update the plan if it changed, and update the guide (EN + FR).

## Git workflow (decision 0003)
- Remote `origin` = `github.com/rabiibanine/oracledb-travelagency`, default branch `main`.
- **Never commit to `main` directly.** Work on a feature branch (`feat/...`, `fix/...`, `docs/...`, `chore/...`).
- When a branch's work is done, **show Rabii the changes first and wait for Rabii's OK**. Only after the OK: commit, push the branch, open a PR into `main`.
- Rabii merges the PR on GitHub, then pulls `main` locally. Start the next branch from the updated `main`.
- **Exception (decision 0011):** for phases 2 to 8, Rabii asked the agent to merge its own PRs with `gh` once tests pass, and to keep going without waiting. Still one branch + PR per phase, never a direct push to `main`.
