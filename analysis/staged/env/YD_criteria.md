# YD criteria: why E2 YC gains little in strong wind although its drag is right (diagnosis)

Written 2026-12-01 before any YD flight beyond a mechanics pilot. The user: "làm đi".

## Why

YC (`YC.md`):
- the drag is now right (0.98–0.99× the truth);
- light wind gains 1.21–1.23 at long horizons;
- strong wind only 1.05–1.08. On the 32 strong-wind flights whose drag is within 15 %, E2 YC / E2 v2 is 1.12–1.22, against O-drag's 1.46–2.06.

The existing data hint at two causes (weak correlations):
- **H-sig:** the calibration's own uncertainty, 5.8 % median in strong wind against O-drag's 2 % floor. Flights with a larger sig_rel gain less (Spearman −0.24 to −0.32).
- **H-mis:** the YC mission changes the wind law learned in strong wind: T 2.5 s against 3.7 s, q 0.114 against 0.098.

## Two diagnostic flyers (`wpn_simulate`; no truth)

| flyer | what it is | answers |
|---|---|---|
| **e2cf** | E2 YC, with the calibrated drag carrying the floor uncertainty (2 %, `sig_floor_rel`) instead of the calibration's own | H-sig |
| **e2oy** | E2 v2 exactly (old calibration), flown on the YC mission | H-mis: the mission's own effect |

## Flights

- `s3_cells('ycd')`, `yd_jobs`; `env_matlab_run('yd')`.
- S3's 150 segments × 2 = **300 flights**, about 7–8 h.
- Then `env_matlab_run('summaryyd')` (exports `lh_features.csv`) and `python experiments/ml/yd_eval.py`.

## Reading (fixed now)

**Logged:** per class and W (20–200), paired HL of L\* with CIs for e2cf / e2c, e2cf / E2 v2, e2oy / E2 v2, E2 YC / E2 v2, and O-drag / E2 v2.

**Labels** (strong wind, W 100 **and** 200):

| label | condition |
|---|---|
| **SIG** | e2cf / e2c ≥ 1.10 and e2cf / E2 v2 ≥ 1.15, both with the CI lower bound > 1 |
| **MISSION-HARM** | e2oy / E2 v2 has its CI upper bound < 1 |

**Reading, in this order:**
1. **SIG** → the calibration's uncertainty is the cause. Next: how that uncertainty is estimated (then the phase-1 rules again).
2. **MISSION-HARM** → the YC mission itself costs in strong wind. Next: keep the heading-change loops out of the wind law.
3. **Neither** → the residual drag error, or another cause. To the user.

## Pilot

One Octave flight of each, mechanics only:
- the floor is applied (`e1cal.sig_rel` = 0.02);
- e2oy uses the old calibration on the YC mission.

## Pilot result (Octave, 2026-12-01; seed 92781; mechanics only)

- **e2cf:** entered the final pass; the whole-series fit (form M, three holdout RMSEs); `sig_rel` = [0.02 0.02] (the floor applied); heading range 180° over 525 fixes.
- **e2oy:** entered; the old calibration (form Q, two holdout RMSEs) on the YC mission (heading range 180°).
- Run time 787–831 s each.
