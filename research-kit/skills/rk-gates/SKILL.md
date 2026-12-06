---
name: rk-gates
description: Use to decide whether to stop and ask the user or to keep working - the human-in-the-loop gate policy of the research kit (CoPilot mode by default - pause only at high-leverage decisions, never for routine steps)
---

# Human gates

**Background (AutoResearchClaw §4.4).** Their ablation over seven intervention modes found that **targeted intervention at a few high-leverage points beats both full autonomy and step-by-step approval**. This kit's default is that **CoPilot** mode.

## Always stop and ask (gates)

1. **Direction:** a new research question, a new main hypothesis or method, a change of the plan, dropping or adding a contribution.
2. **Experiment design** of a stage that costs many hours of the user's machine, or uses the final test data.
3. **A FAIL**, or a result that contradicts the plan. Give hypotheses and the pre-written options, and let the user choose.
4. **Claims:** what the paper or the advisor will be told is a finding.
5. **Anything irreversible or outward-facing:** deleting data, publishing, contacting people, spending money, accounts and credentials.
6. **A conflict with the project's rules**, or with the advisor's stated principles.

## Never stop for (keep working, record in the decision log)

- implementation details inside an agreed design;
- bug fixes, tests, refactors;
- pilots;
- data preparation within the agreed split;
- choices with a sensible default (state it in one line);
- updating the map and the lessons.

## How to ask

- **One message, and the question stands on its own:**
  - what was found (with numbers);
  - the options (at most 3–4), with a recommendation first;
  - what each option costs.
- **Use the user's language, plain words.**
- **While waiting:** do any independent work the gate does not block.

## SmartPause (adapt the policy)

- **Where the user often overrides you:** add that kind of decision to the gate list (record a lesson, category `communication`).
- **Where the user always just says "làm đi" / "go ahead":** stop asking for that kind of decision, and say so once.
