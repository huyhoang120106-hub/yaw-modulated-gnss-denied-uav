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

## 2026-11-01: WFIP2 replaces NREL M5 (user)

- NREL NWTC M5 is no longer available (NREL renamed NLR; the M5 archive was removed).
- Moderate/strong wind source is now **WFIP2 sonic data, Wind Data Hub, CC-BY 4.0**:
  `met.z21` (sonics 3/10/21 m, 20 Hz), alternative `met.z19` (3/10/17 m). The 21 m (or 17 m)
  sonic is used with **no height conversion**.
- `analysis/PLAN_v3.md` section 2 updated (data table and the height-conversion bullet).
  The other mentions of "NREL M5" / "NREL days" in PLAN_v3 (sections 4 P1–P6, 5, 6, 7) are
  left as written and **read as WFIP2**.
- Rule R7 in `analysis/staged/P1_rules.md`; instructions in `data/README_wind.md`.

## 2026-11-01: P1 gate passed conditionally; WFIP2 raw format corrected

- No 20 Hz WFIP2 series yet (only the 15-min b0 product). Options were put to the user;
  the user answered "tự làm đi" (do it yourself), taken as approval of the recommended option:
  - **P1 gate: conditional pass.** Light wind: MoTUS 20 Hz measured. Moderate/strong: WFIP2
    b0 calibration days give the measured 15-min mean and turbulence variance; until the 20 Hz
    files arrive, P2 may use Dryden turbulence driven by these measured statistics, as PLAN_v3
    P2 allows ("or Dryden if P1 failed"). P2 results for these classes are labelled
    "Dryden calibrated to measured statistics", not "measured wind".
  - **Condition:** the 20 Hz level-00 files of the R9 calibration days must be in hand before
    P4a (spectra for the bound) and P2's moderate/strong class is then re-run on measured wind.
    Test days are fetched only before P6.
- Raw format: the Hub metadata and example file give u, v in columns 9, 10 (12 columns, no qc);
  the converter follows the Hub (rule R9).

## 2026-11-01: user answers to PLAN_v3 section 7 and open P1 points

- Direction approved: (A) + (C) + validation on real flight logs.
- No lab flight logs; real-log validation uses public logs only.
- Wind source change NREL M5 -> WFIP2 approved.
- NN by wind class (P3): kept as planned, only if P2 shows headroom; dropped if not suitable.
- Journal: later.
- WFIP2 day rule: left to Claude; the committed day-median rule (R3/R7/R8) is kept.
- INSANE: later, when P5 needs it.
- WDH account: the user has one; the 20 Hz download is done when `WDH_USER` / `WDH_PASS`
  are set in the environment (a new session picks them up).
