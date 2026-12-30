# TD result: E2 v2's bad tail is (at W 50) its state at the loss, fixable; 2026-11-30

- Criteria: `TD_criteria.md` (35f944e). Run: the user's MATLAB (`tddiag`). The output is in the conversation; the key lines are below.
- **W 50: STATE AT THE LOSS.**
  - Median O-init / E2 v2 on E2 v2's 15 lowest-L\* segments: **1.70** (1.26 on all).
  - E2 v2's 10 s drift rate there: **1.29 m/s** against 0.33 on all (3.9×).
- **W 20: MIXED** (1.28 against 1.12; drift the same 1.29 / 0.33 m/s).
- **On the same worst segments, VB(s) drifts at 0.67–0.78 m/s** (median). E2 v2's error at the loss is about twice VB(s)'s there.
- **The worst segments:** 10 / 11 of 15 strong wind; vibration mostly low.

## Hypothesis (to be tested by a change with its own criteria)

E2 v2's learned law on these flights has a large σ (0.84–0.87 m/s) and a long T (7–8.5 s). This means a large wind process noise, so its wind estimate follows the GNSS noise and the unmodelled forces closely, and is noisy at the instant of the loss. After the loss, that error is integrated.

VB(s) keeps a small nominal gust noise, so its estimate is smoother. O-init, which starts from the truth's 10 s low-pass wind, does far better on the same segments.
