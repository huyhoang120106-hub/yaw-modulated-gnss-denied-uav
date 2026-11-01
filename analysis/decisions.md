# Decisions log

## 2026-11-01: switch to PLAN_v3

Plan: `analysis/PLAN_v3.md` (user + advisor, written outside the repo, committed unchanged).
It replaces `PLAN.md` (2026-10-13) as the research direction.

| Item | Decision | Evidence |
|---|---|---|
| (B) conformal escape time | **Closed.** Dev: M1 / M2 efficiency <= 0.98 x M0b (rule needed 1.10 x). The test run (seeds 93201-93400) was **not** run. | `analysis/staged/stage5.md` |
| FEJ variant (M0c) | Closed: identical to E0-std at 200 Hz. | `analysis/staged/stage5.md` |
| WP-N NN control correction | Negative result, closed. | WP-N report |
| Old Stage 5b (yaw window before t_loss) | **Cancelled** by the user, replaced by P2. 6 of 150 flights had run (S0, seeds 92101-92106); their files moved to `results/superseded/` (not in git). No result was evaluated. Code from fe98ec8 stays as record, unused. | this file |
| `analysis/criterion_escape_v2.md` | Kept frozen (ece4b21) as a record; not the active criterion. | — |
| E0-std | Frozen at 87b4e69 (tag `e0-std`, local only: push from the user's machine). | `analysis/staged/stage1c.md` |
