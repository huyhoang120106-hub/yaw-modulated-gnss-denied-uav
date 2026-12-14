---
name: rk-debate
description: Use before committing to a new research direction or design (hypothesis debate) and after a stage's result is in (result debate) - three opposed roles critique each other and a synthesizer writes a short structured verdict, so the session does not simply confirm its own idea
---

# Structured debate

A single reasoner tends to confirm its own hypothesis (AutoResearchClaw §3.2). Force the disagreement explicitly.

## When

- **Hypothesis debate:** before a new direction, a new algorithm, a new metric or a plan change.
- **Result debate:** after a stage's rule has been applied, before anything is told to the user as a finding.
- **Skip it** for mechanical tasks: a bug fix, a rerun, a formatting change.

## How

**If helper agents are available and the user has agreed to them:** run the three roles as three short, independent agents. Give each the same brief and its role only. Then synthesize.

**Otherwise:** write the three roles in sequence, each in its own short section. Each must name at least one concrete point the others missed. **No role may agree by default.**

### Hypothesis debate

- **Innovator:** the boldest version worth testing, and why it could be a breakthrough.
- **Pragmatist:** what it costs (data, run time, code) and what the cheapest decisive test is.
- **Contrarian:**
  - Why it might be wrong, trivial or already published.
  - Which confound or inverse crime would make it look good falsely. An inverse crime is when the truth model equals the filter's model.

### Result debate

- **Optimist:** the strongest supported finding, with numbers and their source file.
- **Skeptic:**
  - Is it significant? Look at the CI and the paired test.
  - Was the rule written before the data, or chosen after?
  - Is the effect driven by one cell, one source or one seed block?
- **Methodologist:** reproducibility (seeds, commit, data split), data leakage, whether the baseline is fair, whether the comparison is paired.

## Output (the synthesizer)

Write it into the stage report, or into `debate_<stage>.md` for the hypothesis debate.

```
## Debate: <stage>, <hypothesis|result>, <date>
Supported (with source): ...
Not supported / open: ...
Main risk: ...
Decision input: Proceed | Refine | Pivot, because ...
Hypotheses (hypothesis debate only), 1-3, each: statement - falsifying test - baseline - data split
```

**Keep it under a page.** The debate is an input to the decision, never a substitute for the pre-registered rule.
