# TD criteria: E2 v2's bad tail, fixable or not? (diagnosis, no flight)

Written 2026-11-30 before the diagnosis is run. The user: win strongly; my call what to do.

## What is known (CSV, verified)

- E2 v2's lowest 10 % of L\* are mostly **strong wind**: 10 of 15 at W 20, 11 of 15 at W 50 (a third expected).
- They are also mostly **low vibration**: 10 and 9 of 15.
- Their laws have larger σ (0.84–0.87 vs 0.69 m/s) and longer T (7–8.5 vs 3.7 s).
- Only in strong wind is E2 v2's 5 % quantile below VB(s)'s:
  - W 20: 34 vs 42 m;
  - W 50: 60 vs 77 m.
- In light and moderate wind it is equal or higher.

## Question and reading (`td_diag`; `env_matlab_run('tddiag')`)

On E2 v2's 15 lowest-L\* segments per W:
- L\* of O-init (perfect state and drag at the loss, then on its own);
- the 10 s drift rate after the entry (a proxy of the velocity and wind error at the loss).

| label | condition | then |
|---|---|---|
| **STATE AT THE LOSS** (fixable) | median O-init / E2 v2 ≥ 1.5 on the worst 15, **and** E2 v2's median drift rate there ≥ 2× its median on all | design a fix of E2 v2's state at the loss in strong, long-gust wind, with its own criteria |
| **WIND AFTER THE LOSS** (not fixable by any estimator of this kind) | median O-init / E2 v2 < 1.2 on the worst 15 | the tail is reported as a limit |
| **MIXED / UNRESOLVED** | otherwise | to the user |
