---
name: rk-project-map
description: Use at the start of every task or session in a repository with the research kit, before reading anything else, and after any result, decision or stage change - keeps the one-page PROJECT_MAP.md (stage diagram, key numbers with sources, file map, next action, rules, risks) current so a new session need not re-read the history
---

# Project map

`PROJECT_MAP.md` (in `research/` or `analysis/`; the template is in `<kit>/templates/PROJECT_MAP.md`) is the one-page entry point of a research project.

## At the start

1. Read the map.
2. Read only the files the task needs, following the map's pointers.
3. If a newer file disagrees with the map, the file wins. Then fix the map.

## Update it, in the same commit as the change, when

- **A stage gets a result:** update its diagram node (`done` / `run` / `todo`), the key-numbers table and "Next action".
- **A run starts or ends** on the user's machine.
- **The user decides something**, or the plan changes.
- **A main file, data set, method or seed block** is added.

## Rules

- **One page.** Every number in the map comes with its source file. Point to files; do not copy them.
- **Keep the update date in the title.** Keep the Mermaid diagram valid.
- **The map summarises.** It never overrides the project's rules or a criteria file.
