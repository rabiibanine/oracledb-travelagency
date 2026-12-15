# 0004: French deliverables, LaTeX report with Plus Jakarta Sans + Inter

- **Date:** 2026-12-15
- **Status:** Accepted
- **Decided by:** Rabii

## Decision
- The report, script comments and script messages are written in French.
- The report is written in LaTeX, compiled with XeLaTeX or LuaLaTeX (`fontspec`), with Plus Jakarta Sans for titles and Inter for body text.

## Consequences
TeX Live (with XeTeX/LuaTeX) and both fonts must be installed. Both fonts are under the SIL Open Font License, so they could also be bundled in `report/fonts/` so that Yahya can build the report without installing them.
