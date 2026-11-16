# G4b result: per-group calibration of E1h's prediction

- Criteria: `G4b_criteria.md` (4cbb96b).
- Run on the user's MATLAB: fit V3 (279), validation OHR (288).
- Output: `G4b_output.txt`.

## Decision: **FAIL** (by the fixed rule)

**Misses are now balanced by group:** 2.0–6.1 % per group, and 3.5 % / 4.2 % pooled — met. In G4, the low-vibration vehicles had 16–18 %.

**But the prediction is still too cautious in every group:** median L̂/L* 0.37–0.44 (pooled 0.39 / 0.42) against ≥ 0.7.

κ̂ per measured-vibration group (σ ×, W 20 / 50):

| group | W 20 | W 50 |
|---|---|---|
| low | 1.54 | 2.37 |
| mid | 1.21 | 1.63 |
| high | 1.14 | 1.33 |

## Cause hypotheses (not tested; nothing fixed)

- **P1 (spread that cannot be predicted).**
  - The wind after the loss is unknowable, so flights with the same state at the loss reach their W/2 at very different distances.
  - Any prediction that cannot tell those flights apart must sit at the low tail of L* to miss ≤ 5 %. Its median ratio is then about q05(L*)/median(L*).
  - If that is near 0.4, G4's 0.7 is out of reach for any calibration of the filter's covariance, and possibly for any estimator.
- **P2 (weak per-flight information).** The filter's covariance hardly separates good flights from bad ones, so a scale cannot sharpen it.

## Diagnosis proposed (minutes, no flight): `g4_spread.m`

- Per cell and W: q05(L*)/median(L*) of E1h's flights, the best ratio for any prediction constant within the cell.
- The rank correlation between E1h's own radius at 60 s and its L*.
- Reading, fixed with the script: a best ratio below 0.7 in most cells supports P1.

## The next decision is the user's

The threshold 0.7 is not changed here; CLAUDE.md forbids loosening a threshold after a result. If P1 holds, the gate as written cannot be met by calibration. What to do then (accept an honest but cautious bound, or redefine what is predicted) is a design decision for the user.
