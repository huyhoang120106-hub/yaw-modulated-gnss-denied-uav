---
name: rk-research-workflow
description: Use for any research task in a repository that has the research kit installed (a research/ or analysis/ folder with PROJECT_MAP.md, LESSONS.jsonl) - the stage loop (map -> lessons -> criteria -> pilot -> run -> verify -> debate -> Proceed/Refine/Pivot -> map), and which other rk-* skill to call at each step
---

# Research workflow (the kit's master loop)

Adapted from the five mechanisms of AutoResearchClaw (Liu et al., arXiv 2605.20025, MIT). Their pipeline is a stand-alone LLM program; here the same mechanisms run inside the working session:
- structured debate;
- self-healing Proceed / Refine / Pivot;
- verifiable reporting;
- human gates at high-leverage points;
- cross-run lessons.

**The project's own rules file (CLAUDE.md or equivalent) wins on every conflict.**

## The loop, for every stage

| step | what | skill |
|---|---|---|
| 0. Orient | Read the project map, then only the files the task needs. | rk-project-map |
| 1. Recall | List the top lessons for this stage's category and apply them. | rk-lessons |
| 2. Hypothesise | For a new direction or design: a short debate (Innovator / Pragmatist / Contrarian). It yields 1–3 falsifiable hypotheses with a test and a baseline each. | rk-debate |
| 3. Pre-register | Write the stage's criteria file **before any run**: question, data split, metric, fixed decision rule, and what each outcome means. Commit it. | templates/STAGE_criteria.md |
| 4. Pilot | Small run to check the mechanics. Revisions after the pilot are disclosed in the criteria file, before the real run. | — |
| 5. Run | The real run. Long runs on the user's machine get exact commands and a time estimate. | — |
| 6. Verify | Every number in the report must be traceable to an output file, and every citation must be checked. | rk-verify |
| 7. Judge | Apply the fixed rule. Then a result debate (Optimist / Skeptic / Methodologist) separates supported from unsupported claims. | rk-debate |
| 8. Decide | **Proceed** (the evidence supports the next step), **Refine** (the direction holds but the result is weak: fix and rerun on fresh data), or **Pivot** (the approach is flawed: back to step 2 with the failure as new evidence). A FAIL is information: record why. | — |
| 9. Record | Write the stage report, add lessons from any error or surprise, update the map. Commit. | rk-lessons, rk-project-map |
| Gate | At the high-leverage points, stop and ask the user. Everywhere else, keep going. | rk-gates |

## Hard rules (also when the project's rules say nothing)

- **No result without a pre-registered rule.** Never loosen a threshold after seeing numbers. A post-hoc change is disclosed, and confirmed on fresh data.
- **Every number the user or the paper sees comes from an output file** (rk-verify). Never round in the favourable direction. Never report a number from memory.
- **No overclaiming.** Say what the metric measures, not what it suggests. An audit of the project this kit came from found exactly this error: a "share outside the 95 % ellipse" was told as "share of flights lost".
- **Before writing any plan, re-read the standing decisions** in the map and the decision log. The same audit found two plans written against earlier decisions.
- **Fresh data for any claim.** Data used to choose, tune or debug a method is never the data that confirms it.
- **Helper agents** (if available and the user agrees) get read-only or isolated tasks with a precise brief. They never commit. Their file:line references are spot-checked before use.

## Talking to the user

- Use the user's language, in plain words.
- Lead with the answer, then the evidence.
- Say plainly what failed and what is not yet known.
