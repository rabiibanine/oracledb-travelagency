# Walkthrough 07: The report (phase 7)

> French version: [`../fr/07-rapport.md`](../fr/07-rapport.md)
> Deliverable: *"a 10 to 15 page report"*. Result: `report/rapport.pdf`, 15 pages (title page and table of contents included).

## 1. Files

| File | Role |
|---|---|
| `report/rapport.tex` | The whole report, in French |
| `report/rapport.pdf` | Built version, committed (it is the deliverable) |
| `report/build.sh` | Runs XeLaTeX twice (the 2nd pass fills the table of contents) |
| `report/fonts/` | Plus Jakarta Sans (titles) and Inter (body), with their OFL licence files |

## 2. Build

```bash
./report/build.sh
```

Needs TeX Live with `xelatex`, `fontspec` and `babel-french` (Arch: `texlive-xetex`, `texlive-langfrench`). No font to install: they are loaded from `report/fonts/` by path. If it fails, read `report/rapport.log`.

## 3. Outline

1. Introduction: the subject and what was delivered
2. Environment and architecture: Docker image choice, bind mounts, CDB / PDB table, why XEPDB1 was dropped
3. Agency schema and data: the 6 tables, seeded generator, consistency checks
4. Users, roles, profiles: profile table, nested roles, quotas, the 17 security tests
5. PL/SQL: package, cursors, triggers, scheduler job, 19 tests
6. Service PDB and continuous workload: HEARTBEAT and the gap measurement
7. Backup strategy: snapshot + marker verification, cold manual / RMAN, ARCHIVELOG, hot manual / RMAN, measured sizes and times
8. NOARCHIVELOG restore: whole CDB down, whole CDB restored, marker lost
9. Sujet 6 scenario: only AGENCE_PDB down, manual and RMAN PDB-only restores, verification table
10. Failure-handling approach (point 6 of the brief) + NOARCHIVELOG vs ARCHIVELOG summary box
11. Manual vs RMAN, difficulties, conclusion
Appendix: list of scripts.

## 4. Choices

- Outputs are **copied text from real runs** (listings), not screenshots. Every number in the report (sizes, durations, row counts, 1.3 s gap) comes from the runs described in walkthroughs 05 and 06.
- Static fonts, not the variable ones (fontspec + XeLaTeX handle variable fonts poorly). Body bold uses Inter SemiBold.
- Code font: Latin Modern Mono, present in every TeX install.

## 5. Things to adapt before handing in

- Title page: Université Hassan 1er / ENSA Berrechid logos (`report/img/`), Génie Informatique, Rabii Banine and Yahya Bachri, supervised by Pr. Imane Sahmi, academic year 2026–2027 (`\begin{titlepage}` block).
- If you re-run the scenarios and get different timings, update the tables in sections 7, 8 and 9.
- If your teacher wants screenshots, the listings can be replaced by `\includegraphics`.
