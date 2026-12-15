# 0003: Feature branches, review before commit, PR into main

- **Date:** 2026-12-15
- **Status:** Accepted
- **Decided by:** Rabii

## Decision
No direct commits to `main`. Each piece of work goes on a feature branch. When it is done, the changes are shown to Rabii; after Rabii's OK they are committed, the branch is pushed and a PR is opened. Rabii merges on GitHub and pulls `main` locally.

## Consequences
Agents leave work uncommitted on the branch until Rabii approves. Each branch should be small enough to review quickly.
