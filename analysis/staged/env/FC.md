# Run `fc`: result (run 51114189364, commit e6d8f75; criteria `FC_criteria.md`, committed in b21161c before the flights)
1807 / 1807 flights, 82 / 82 jobs green, MATLAB tests green on b21161c (no code change after it). Mechanics K0-K4, L, X: **PASS**. Dev numbers: never a paper result.

## Verdict by the fixed reading
- **LAW: AHEAD at W 20 and W 50.** Learning the wind law in the flight beats the strongest constant law tried, by 1.116 [1.060, 1.219] at +-10 m and 1.254 [1.144, 1.473] at +-25 m (both `e0cm5_pool`).
- **IAE, VB, PX4: AHEAD of the strongest member at both widths.**

| family | strongest at W 20 | e2cm5 / it | before | strongest at W 50 | e2cm5 / it | before |
|---|---|---|---|---|---|---|
| LAW (E2 without learning) | `e0cm5_pool` | 1.116 [1.060, 1.219] | 1.121 | `e0cm5_pool` | 1.254 [1.144, 1.473] | 1.377 |
| IAE | `iaer1005_pool` | 1.224 [1.157, 1.309] | 1.265 | `iaer1005_q10` | 1.426 [1.299, 1.657] | 1.628 |
| VB | `vb5_pool` | 1.226 [1.162, 1.314] | 1.258 | `vb5_q05` | 1.460 [1.310, 1.700] | 1.616 |
| PX4 | `e0p_def_cm` | 1.240 [1.134, 1.334] | 1.289 | `e0p_def_cm` | 1.489 [1.362, 1.736] | 1.587 |

"before" = against the unchanged rival of the family, same cross-fit. So the untuned rivals did flatter E2: by 0.005 to 0.05 at W 20 and by 0.10 to 0.20 at W 50.
The intervals are wider than the +-0.03 foreseen in the criteria, because the scale is re-chosen on half of the days in every replicate.

## Checks after the verdict (exploratory, own code, not part of the rule)
- Independent recomputation from the export tables: the same ratios and the same strongest members to 3 decimals.
- 200 random halves of days, strongest member re-chosen each time: LAW 1.104-1.134 (W 20) and 1.250-1.341 (W 50); all four families above 1 in 200 of 200. Leaving out any one day: LAW >= 1.091 / 1.263.
- Sources, W 20, against `e0cm5_pool`: ASIT 1.18, MoTUS 1.10, WFIP2 1.05. Classes: light 1.18, moderate 1.09, strong 1.06.
- **Where the gain comes from.** The tuned constant already recovers most of the ACCURACY: median L* 146 m against 156 m (paired median ratio 1.06; the untuned one 1.16). What stays is mostly that
  E2's own bound fits the day: the constant loses 7 of 139 flights where E2 loses 2, and it travels less far (hypothesis, consistent with `RL.md`).

## What this does not show
- Dev segments: E2 v5 was developed and gated on them, so its number is optimistic; the constants come from S7. S7 and S8 must confirm.
- "Strongest constant" = the strongest of five tried, not of all possible. The pooled constant needed E2's own identification on 600 flights of the same sites.
- In strong wind the lead over the constant is small (1.06 / 1.04, descriptive).

## Consequence (criteria Section 4)
1. New S8 hypothesis P3: e2cm5 / `e0cm5_pool` > 1 at W 20. To be written into `S78_criteria.md` before S8.
2. Stronger S8 opponents: `iaer1005_pool`, `iaer1005_q10`, `vb5_pool`, `vb5_q05`, `e0p_def_cm`, and the twin `e0cm5_pool`: 6 flyers x 600 S7 segments = 3600 flights, about 5 h at the speed of this run. Needs the user.
3. E2 is not changed.

## Table as printed by `fc_eval.py`
```
fc mechanics: PASS
W 20 (+-10 m), one scale per flyer cross-fitted by day, 139 segments. e2cm5: mean S 98.6 m, lost 2, median L* 156 m
  LAW  e0cm5          mean S   88.0 m, lost  3, median L*  132 m; e2cm5 / it 1.121 [1.062, 1.218] | light / moderate / strong 1.24 / 1.07 / 1.05
  LAW  e0cm5_q05      mean S   87.6 m, lost  3, median L*  132 m; e2cm5 / it 1.126 [1.062, 1.203] | light / moderate / strong 1.24 / 1.08 / 1.06
  LAW  e0cm5_q10      mean S   86.5 m, lost  4, median L*  132 m; e2cm5 / it 1.141 [1.075, 1.225] | light / moderate / strong 1.24 / 1.10 / 1.06
  LAW  e0cm5_med      mean S   84.5 m, lost  6, median L*  150 m; e2cm5 / it 1.168 [1.061, 1.265] | light / moderate / strong 1.20 / 1.18 / 1.11
  LAW *e0cm5_pool     mean S   88.4 m, lost  7, median L*  146 m; e2cm5 / it 1.116 [1.060, 1.219] | light / moderate / strong 1.18 / 1.09 / 1.06
  LAW at W 20: AHEAD of its strongest member e0cm5_pool
  IAE  iaer1005       mean S   77.9 m, lost  2, median L*  116 m; e2cm5 / it 1.265 [1.194, 1.373] | light / moderate / strong 1.37 / 1.22 / 1.20
  IAE  iaer1005_q05   mean S   77.7 m, lost  5, median L*  124 m; e2cm5 / it 1.270 [1.185, 1.372] | light / moderate / strong 1.35 / 1.22 / 1.24
  IAE  iaer1005_q10   mean S   78.5 m, lost  6, median L*  125 m; e2cm5 / it 1.256 [1.157, 1.330] | light / moderate / strong 1.36 / 1.22 / 1.19
  IAE  iaer1005_med   mean S   72.4 m, lost  5, median L*  127 m; e2cm5 / it 1.363 [1.232, 1.503] | light / moderate / strong 1.40 / 1.36 / 1.32
  IAE *iaer1005_pool  mean S   80.6 m, lost  7, median L*  133 m; e2cm5 / it 1.224 [1.157, 1.309] | light / moderate / strong 1.25 / 1.25 / 1.16
  IAE  iaer1005_our   mean S   79.7 m, lost  4, median L*  117 m; e2cm5 / it 1.237 [1.171, 1.329] | light / moderate / strong 1.35 / 1.19 / 1.15
  IAE at W 20: AHEAD of its strongest member iaer1005_pool
  VB   vb5            mean S   78.4 m, lost  4, median L*  116 m; e2cm5 / it 1.258 [1.181, 1.344] | light / moderate / strong 1.38 / 1.21 / 1.17
  VB   vb5_q05        mean S   79.6 m, lost  4, median L*  125 m; e2cm5 / it 1.239 [1.174, 1.364] | light / moderate / strong 1.32 / 1.20 / 1.19
  VB  *vb5_pool       mean S   80.4 m, lost  7, median L*  133 m; e2cm5 / it 1.226 [1.162, 1.314] | light / moderate / strong 1.25 / 1.25 / 1.17
  VB at W 20: AHEAD of its strongest member vb5_pool
  PX4  e0p_def        mean S   76.5 m, lost  4, median L*  124 m; e2cm5 / it 1.289 [1.218, 1.401] | light / moderate / strong 1.41 / 1.22 / 1.22
  PX4 *e0p_def_cm     mean S   79.5 m, lost  4, median L*  131 m; e2cm5 / it 1.240 [1.134, 1.334] | light / moderate / strong 1.38 / 1.21 / 1.12
  PX4 at W 20: AHEAD of its strongest member e0p_def_cm
W 50 (+-25 m), one scale per flyer cross-fitted by day, 139 segments. e2cm5: mean S 184.2 m, lost 6, median L* 326 m
  LAW  e0cm5          mean S  133.8 m, lost  3, median L*  229 m; e2cm5 / it 1.377 [1.235, 1.562] | light / moderate / strong 1.65 / 1.30 / 1.14
  LAW  e0cm5_q05      mean S  141.1 m, lost  6, median L*  228 m; e2cm5 / it 1.306 [1.182, 1.522] | light / moderate / strong 1.53 / 1.25 / 1.09
  LAW  e0cm5_q10      mean S  138.2 m, lost  6, median L*  214 m; e2cm5 / it 1.333 [1.208, 1.546] | light / moderate / strong 1.56 / 1.28 / 1.11
  LAW  e0cm5_med      mean S  139.4 m, lost  5, median L*  324 m; e2cm5 / it 1.321 [1.142, 1.526] | light / moderate / strong 1.52 / 1.29 / 1.10
  LAW *e0cm5_pool     mean S  146.9 m, lost  9, median L*  300 m; e2cm5 / it 1.254 [1.144, 1.473] | light / moderate / strong 1.42 / 1.26 / 1.04
  LAW at W 50: AHEAD of its strongest member e0cm5_pool
  IAE  iaer1005       mean S  113.2 m, lost  5, median L*  174 m; e2cm5 / it 1.628 [1.481, 1.881] | light / moderate / strong 1.94 / 1.49 / 1.40
  IAE  iaer1005_q05   mean S  121.8 m, lost  7, median L*  194 m; e2cm5 / it 1.513 [1.340, 1.734] | light / moderate / strong 1.77 / 1.39 / 1.33
  IAE *iaer1005_q10   mean S  129.2 m, lost  5, median L*  188 m; e2cm5 / it 1.426 [1.299, 1.657] | light / moderate / strong 1.75 / 1.33 / 1.16
  IAE  iaer1005_med   mean S  102.6 m, lost  7, median L*  232 m; e2cm5 / it 1.795 [1.459, 2.113] | light / moderate / strong 2.06 / 1.68 / 1.58
  IAE  iaer1005_pool  mean S  115.9 m, lost  7, median L*  239 m; e2cm5 / it 1.589 [1.425, 1.812] | light / moderate / strong 1.82 / 1.52 / 1.37
  IAE  iaer1005_our   mean S  118.7 m, lost  5, median L*  187 m; e2cm5 / it 1.552 [1.388, 1.813] | light / moderate / strong 1.88 / 1.44 / 1.29
  IAE at W 50: AHEAD of its strongest member iaer1005_q10
  VB   vb5            mean S  114.0 m, lost  4, median L*  175 m; e2cm5 / it 1.616 [1.456, 1.851] | light / moderate / strong 1.95 / 1.49 / 1.37
  VB  *vb5_q05        mean S  126.2 m, lost  6, median L*  195 m; e2cm5 / it 1.460 [1.310, 1.700] | light / moderate / strong 1.74 / 1.35 / 1.25
  VB   vb5_pool       mean S  114.1 m, lost  6, median L*  241 m; e2cm5 / it 1.614 [1.399, 1.822] | light / moderate / strong 1.86 / 1.52 / 1.41
  VB at W 50: AHEAD of its strongest member vb5_q05
  PX4  e0p_def        mean S  116.1 m, lost  4, median L*  168 m; e2cm5 / it 1.587 [1.440, 1.809] | light / moderate / strong 1.98 / 1.47 / 1.28
  PX4 *e0p_def_cm     mean S  123.7 m, lost  6, median L*  172 m; e2cm5 / it 1.489 [1.362, 1.736] | light / moderate / strong 1.87 / 1.38 / 1.19
  PX4 at W 50: AHEAD of its strongest member e0p_def_cm
READING (FC_criteria.md Section 4):
  LAW-20: learning in the flight beats the best constant law at +-10 m; it becomes a gated hypothesis of S8
  RIVALS: ahead of the strongest IAE, VB and PX4 at both widths
```

## The same trade-off read the other way: lost flights at EQUAL flown distance (exploratory, 2026-12-22, after the results)
Question of the user: the lead in distance looks small. Every flyer has one curve (scale c -> mean commanded distance, share lost). The rule compares distance at equal safety;
here safety at equal distance: E2 at its own scale (lost <= 5 %), every rival at the scale that gives the same mean commanded distance (`analysis/diag_same/`).

| +-10 m, mean distance about 100 m | S7, 597 flights, share lost [90 % by day] | times E2 |
|---|---|---|
| `e2cm5` | 4.7 % | 1 |
| `e0cm5` (no learning) | 16.2 % [13.6, 18.8] | 3.4 [2.5, 4.7] |
| `e0p_def` | 21.5 % [18.0, 24.9] | 4.5 [3.3, 6.5] |
| `vb5` | 29.9 % [26.0, 34.2] | 6.3 [4.7, 8.7] |
| `iaer1005` | 31.9 % [27.9, 35.9] | 6.7 [5.1, 9.3] |

- At +-25 m (mean 171 m): E2 3.7 %, no learning 25.7 %, the three others 51-53 %.
- Tuned rivals, dev only (139 flights, 100 m): E2 1.4 % (2 flights, so very uncertain), `e0cm5_pool` 10.5 %, `e0p_def_cm` 19 %, `iaer1005_pool` 21 %, `vb5_pool` 20 %.
- In-sample, scales of E2 chosen on the same flights; the S7 rivals are the untuned ones. It is NOT a new main criterion. To be used in the paper it must be written into `S78_criteria.md` as a secondary result before S8.
- Head room: E2 commands about 60 % of its true distance (median). L31 found that most of the flight-to-flight spread cannot be foreseen at the loss, and the regime scales did not hold (DG2), so no further tuning of the stop is proposed.

**Correction (2026-12-23, `STRONG_diag.md`):** `e0p_def_cm` receives a perfect three-axis field (tilt information), the other flyers a heading only. It is not an equal-sensor rival; the comparison favours PX4.
