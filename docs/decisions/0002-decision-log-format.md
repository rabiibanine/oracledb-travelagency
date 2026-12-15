# 0002: How decisions and changes are tracked

- **Date:** 2026-12-15
- **Status:** Accepted (requested by Rabii)
- **Decided by:** Rabii

## Context
Rabii asked for a way to document changes so that later sessions (human or AI) know past decisions.

## Decision
- `AGENTS.md` holds the project brief and rules; `CLAUDE.md` contains only `@AGENTS.md` (Claude Code reads CLAUDE.md, not AGENTS.md, and supports `@file` imports).
- `docs/decisions/NNNN-*.md`: one ADR-style file per decision.
- `CHANGELOG.md`: dated log of repo changes, newest first.

## Consequences
Every change that matters updates the changelog in the same commit; every choice between alternatives gets a decision file.
