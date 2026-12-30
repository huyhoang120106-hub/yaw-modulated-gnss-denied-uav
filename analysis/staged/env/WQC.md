# WQC — wind-data quality control (2026-12-14)

Criteria: `analysis/staged/env/WQC_criteria.md` (commit d19f371, before the data were touched).
Code: `experiments/wd/wind_qc.py`, `experiments/wd/s3_qc_apply.py`; test `experiments/wd/test_wind_qc.py`.
Command: `python3 -I experiments/wd/s3_qc_apply.py data` (input `data/s3_wind_raw.mat`, the file as it was).

## Verdict: **FAIL (G3)** — G1 PASS, G2 PASS, G3 FAIL, G4 PASS

## Counts (150 segments, all calibration/dev)

| source | class | n | rejected | median spike frac | max stuck frac |
|---|---|---|---|---|---|
| ASIT | light / moderate / strong | 17 / 16 / 25 | 0 / 0 / 0 | 0.00084 / 0.00141 / 0.00241 | 0 |
| MoTUS | light / moderate | 16 / 17 | 0 / 0 | 0.00056 / 0.00053 | 0 |
| WFIP2 | light / moderate / strong | 17 / 17 / 25 | 2 / 0 / 4 | 0.00088 / 0.00134 / 0.00100 | 0.042 / 0 / 0.092 |

Rejected (6, all WFIP2, all for stuck values): 92696 (0.042), 92699 (0.035), 92753 (0.027),
92759 (0.019), 92775 (0.092), 92787 (0.009 + spikes; flagged total > 1 %).

## Gates

- G1 PASS: the faulty segments of L21 are rejected (stuck 35.4 m/s) or cleaned (spikes).
- G2 PASS: no accepted segment has a horizontal speed above 30 m/s.
- **G3 FAIL**: seed **92772** (ASIT): mean change 0.007 m/s (≤ 0.1), sigma change **22.4 %** (> 10 %).
  Every other accepted segment: largest sigma change 3.2 % (92788), largest mean change 0.015 m/s.
- G4 PASS: `test_wind_qc.py` 5/5.

## Hypothesis for the G3 failure (not acted on)

92772 holds a single 199.6 m/s sample (L21). Horizontal sigma: raw 1.718 m/s; raw with that one
sample removed 1.365 m/s; cleaned 1.334 m/s. So the 22 % change is the fault sample itself, and the
cleaning changes the rest by about 2 %. The gate cannot tell "removed a fault that inflated sigma" from
"reshaped the turbulence". The gate is not loosened; keep-or-reject of 92772 is a user decision.

92772 is not in the 5g / rn_pre set, so 5g does not depend on this decision.

## rn_pre after replacement (WQC rule: next passing seed of the class, day not taken)

92651 92663 92675 92688 92700 92701 92713 92725 92738 92702 92751 92763 **92776** 92788 92800
(92775 → 92776).

## Note

RN 2D (run 49085875941) flew the uncleaned file; its numbers include the faulty segments.

## User decision (2026-12-14)

The user rejected 92772 ("ko ảnh hưởng bỏ"): `USER_REJECT` in `s3_qc_apply.py`, applied after the gates, so G3 stays
reported as FAIL on the cleaned segment. Final: 7 of 150 rejected (6 WFIP2 stuck, 1 ASIT by user decision);
143 accepted. `p3n_run` now refuses any seed with qc_ok = 0 (`data/s3_qc.csv`). rn_pre unchanged by this decision.
