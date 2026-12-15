# 0011: The agent merges its own PRs for the remaining phases

- **Date:** 2026-12-15
- **Status:** Accepted (amends 0003 for phases 2 to 8)
- **Decided by:** Rabii

## Context
Deadline is 2026-12-17. Rabii asked the agent to go through all remaining phases without waiting for a review at each step, and to merge with `gh` itself. Rabii will review the walkthroughs at the end.

## Decision
For each remaining phase the agent still works on a feature branch, commits, pushes and opens a PR, then merges it itself (`gh pr merge --merge --delete-branch`) once its tests pass, and starts the next branch from the updated `main`. Never push directly to `main`.

## Consequences
Rabii pulls `main` at the end and reviews the walkthroughs. Any change requested after that goes in a new branch/PR.
