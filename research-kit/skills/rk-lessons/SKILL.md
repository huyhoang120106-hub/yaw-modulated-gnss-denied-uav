---
name: rk-lessons
description: Use at the start of a stage (recall the most relevant past lessons) and whenever an error, a wrong claim, a failed run or a user correction happens (record a lesson) - a persistent, time-weighted lesson store per project (LESSONS.jsonl) so past mistakes become safeguards
---

# Cross-run lessons

Stateless sessions repeat old failures. The kit keeps a lesson store per project, `LESSONS.jsonl`, next to the project map. Lessons are ranked by severity × a time decay (AutoResearchClaw §3.6):

  w = s · exp(−ln 2 · Δt / T½),  with s in (0, 1] and T½ = 30 days by default.

## Recall (start of a stage)

```
python3 <kit>/skills/rk-lessons/scripts/lessons.py top LESSONS.jsonl [--category CAT] [--n 8] [--half-life 30]
```

Read the list and apply what fits. Mention the ones that change the plan.

## Record (whenever something goes wrong or the user corrects you)

```
python3 <kit>/skills/rk-lessons/scripts/lessons.py add LESSONS.jsonl --category CAT --severity 0.8 \
    --lesson "what went wrong, in one sentence" --mitigation "the safeguard from now on" --source "commit / file"
```

**Categories:** `claims`, `plan`, `stats`, `data`, `code`, `run`, `tooling`, `literature`, `communication`.

**Severity:**

| s | meaning |
|---|---|
| 1.0 | a wrong result or claim reached the user or the repository |
| 0.7 | it was caught before it reached anyone |
| 0.4 | only time was wasted |

## Rules

- One lesson per root cause. Write the cause, not the symptom.
- The mitigation must be checkable: a command, a file to read, a rule.
- Commit `LESSONS.jsonl` with the change that taught the lesson.
- **Never put secrets or personal data in a lesson.**
