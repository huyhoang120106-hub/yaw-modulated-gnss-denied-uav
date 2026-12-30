---
name: project-map
description: Use at the start of every task or session in this repository, before reading anything else, and again after any result, decision or stage change - keeps analysis/PROJECT_MAP.md (the one-page map of the research) current so a new session does not have to re-read the whole history
---

# Project map

`analysis/PROJECT_MAP.md` is the one-page map of this research:
- the research in five lines;
- a stage diagram with each stage's status;
- the next action;
- the key numbers with their source files;
- the flyers, the data, the code map;
- the rules that bite most often;
- the open risks.

## At the start of a task

1. **Read `analysis/PROJECT_MAP.md`.** Do not re-read old transcripts, `decisions.md` in full, or whole stage reports to "catch up".
2. **Then read only what the task needs.** The map points to each file: PLAN_v5's relevant section, the stage's criteria, the summary script, a grep in `wpn_simulate.m`.
3. **If the map and a newer file disagree, the newer file wins.** Then fix the map.

## When to update the map (in the same commit as the change)

- A stage gets a result (PASS / FAIL / ROOM / …): update its node in the diagram (class `done` / `run` / `todo`), the key-numbers table and "Next action".
- A run starts or ends on the user's MATLAB: update "Next action" and the node.
- A user decision or a plan change: update the relevant section and "Open decisions".
- A new flyer, data set, seed block or main file: update tables 4–6.

## How to write it

- **One page.** A number goes in only with its source file. Point to files instead of copying them.
- **Keep the update date in the title line.** Keep the Mermaid diagram valid: `flowchart LR`, nodes with `classDef done / run / todo`.
- **English, as the repository's analysis files.** Talk to the user in simple Vietnamese, as always.
- **CLAUDE.md wins on any conflict.** The map summarises; it never overrides a rule or a criteria file.
