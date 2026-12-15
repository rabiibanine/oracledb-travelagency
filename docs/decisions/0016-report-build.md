# 0016: Report build, bundled fonts and committed PDF

- **Date:** 2026-12-15
- **Status:** Accepted
- **Decided by:** agent (fonts approved by Rabii earlier)

## Decision
- One file `report/rapport.tex`, built with **XeLaTeX** by `report/build.sh` (two passes for the table of contents; `latexmk` is not installed on Rabii's machine).
- Fonts bundled in `report/fonts/` so Yahya needs nothing installed: **Plus Jakarta Sans** static TTF (Medium to ExtraBold) from `github.com/tokotype/PlusJakartaSans`, **Inter 4.1** static OTF (Regular, Italic, SemiBold, Bold and italics) from the `rsms/inter` GitHub release. Both under SIL OFL 1.1 (licence files included). Static files rather than the variable fonts, which fontspec handles poorly under XeLaTeX. Body bold = Inter SemiBold.
- Monospace: Latin Modern Mono, which ships with every TeX distribution (loaded by file name, `lmmono10-regular.otf`).
- Terminal outputs are quoted as text listings copied from real runs, not screenshots: lighter, searchable, and they stay readable in print.
- The built **`report/rapport.pdf` is committed**, since it is a deliverable; build artefacts (`.aux`, `.toc`, `.out`, `.log`) are not.

## Consequences
Rebuild and commit the PDF whenever `rapport.tex` changes.
