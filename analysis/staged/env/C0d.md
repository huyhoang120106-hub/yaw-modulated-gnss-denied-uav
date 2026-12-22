# C0d: 3D oracle bound on the v5 base, dev run - first evaluation FAIL (M5 round-off), second PASS, but O-init is NOT a bound: STOP

Run 51024195443 (GitHub Actions, commit f704934, all 39 jobs success), 834 of 834 flights, criteria `C0_criteria.md` Section 7 (committed fb23b6a before the run).
Dev segments only; nothing here goes into the paper.

## 1. First evaluation (exact M5; verbatim)
```
M0 PASS: 834 rows for 834 expected flights
M1 PASS: complete, readable, finite log, no setup override: 834 of 834; non-entries {'e2cm5': 0, 'iaer1005': 0, 'vb5': 0, 'e0p_def': 0, 'e2oi5': 0, 'e2of5': 0}
M2 PASS: one read within one GNSS period of the entry, state and wind errors at it <= 1e-06: 278 of 278 entered oracle flights
M3 PASS: O-init read no future wind on 139 of 139; O-full wrote it on every outage step on 139 of 139
M4 PASS: real flights without the oracle block 556 of 556; oracle flights labelled 278 of 278
M5 FAIL: both oracles equal e2cm5 until the entry (entry, times, first-loss error, law; strapdown base) -> ['e2oi5:92651', 'e2oi5:92652', 'e2oi5:92653', 'e2oi5:92654', 'e2oi5:92655', 'e2oi5:92657']
M6 PASS: entered share {'e2oi5': 1.0, 'e2of5': 1.0} (>= 0.95); wall <= 3600 s, tilt below the horizontal; median wall per oracle flight 159 s
M7 PASS: export rows 834 for 834 entered flights, L* finite
M8 PASS: workflow tests green on the run commit (--tests-green)
C0 dev mechanics: FAIL
no ratio is printed unless the mechanics pass
```

## 1b. Where M5 fails (read-only look at the pre-entry columns; no distance, no ratio was opened)
M5 asks that both oracles equal `e2cm5` EXACTLY until the entry. Largest difference over the 139 segments:

| column of M5 | e2oi5: segments that differ / max relative | e2of5: segments that differ / max relative |
|---|---|---|
| `law_sig` | 73 / 3.0e-14 | 64 / 3.7e-14 |
| `law_q` | 56 / 7.8e-13 | 54 / 4.8e-13 |
| `e_first` | 73 / 6.1e-12 | 67 / 5.0e-12 |
| `entered`, `t_loss`, `t_regain`, `t_entry`, `law_T`, `strap_flag` | 0 | 0 |

At least one of them differs on 73 (e2oi5) and 67 (e2of5) of 139 segments. The counters `n_law_id`, `n_law_app`, `n_loops`, `cal_n` (not in M5) are equal on every segment.

## 1c. Hypotheses at that point
1. **Round-off between runner machines (likely).** With split `pair`, the flyers of one segment fly on different GitHub machines; different processors can round the last bits differently.
   For it: the sizes (1e-14 to 1e-11), and times, counters and `law_T` equal on every segment. `GH_criteria.md` already accepted a relative 1e-9 between machines for this reason; M5 was written without it.
2. **The oracle block touches the filter before the read (unlikely).** Such a leak would not leave the difference at the last digits, and M2 / M3 show one read, after the entry. Not excluded by a test here.

## 1d. Status at that point
STOP. The decision is the user's: put the relative 1e-9 of `GH_criteria.md` into M5 (a change after seeing M5 fail, not after seeing any ratio) and evaluate the same tables again, with no new flight.

## 2. Second evaluation, same 834 flights (M5 tolerance 1e-9, criteria Section 8, commit 8244b29; verbatim)
```
M0 PASS: 834 rows for 834 expected flights
M1 PASS: complete, readable, finite log, no setup override: 834 of 834; non-entries {'e2cm5': 0, 'iaer1005': 0, 'vb5': 0, 'e0p_def': 0, 'e2oi5': 0, 'e2of5': 0}
M2 PASS: one read within one GNSS period of the entry, state and wind errors at it <= 1e-06: 278 of 278 entered oracle flights
M3 PASS: O-init read no future wind on 139 of 139; O-full wrote it on every outage step on 139 of 139
M4 PASS: real flights without the oracle block 556 of 556; oracle flights labelled 278 of 278
M5 PASS: both oracles equal e2cm5 until the entry (entry and times exactly; first-loss error and law within relative 1e-09; strapdown base)
M6 PASS: entered share {'e2oi5': 1.0, 'e2of5': 1.0} (>= 0.95); wall <= 3600 s, tilt below the horizontal; median wall per oracle flight 159 s
M7 PASS: export rows 834 for 834 entered flights, L* finite
M8 PASS: workflow tests green on the run commit (--tests-green)
C0 dev mechanics: PASS
L* W 20: median m e2cm5 156 (cens 0 %), iaer1005 116 (cens 0 %), vb5 116 (cens 0 %), e0p_def 124 (cens 0 %), e2oi5 148 (cens 0 %), e2of5 791 (cens 1 %); best real flyer e2cm5
  R1 O-init / best real: 0.858 [0.807, 0.914] n 139 TIGHT | light 0.89; moderate 0.82; strong 0.87
  R2 O-init / ours: 0.858 [0.807, 0.914] n 139 NEAR | light 0.89; moderate 0.82; strong 0.87
  RI O-init / IAE: 1.317 [1.173, 1.492] n 139  | light 1.73; moderate 1.20; strong 1.13
  RE ours / IAE: 1.493 [1.347, 1.695] n 139  | light 1.89; moderate 1.41; strong 1.25
  RF O-full / O-init: 4.916 [4.419, 5.449] n 139 FW-4 | light 5.04; moderate 4.95; strong 4.71
L* W 50: median m e2cm5 326 (cens 0 %), iaer1005 174 (cens 0 %), vb5 175 (cens 0 %), e0p_def 168 (cens 0 %), e2oi5 286 (cens 0 %), e2of5 1398 (cens 9 %); best real flyer e2cm5
  R1 O-init / best real: 0.876 [0.795, 0.962] n 139 TIGHT | light 0.91; moderate 0.82; strong 0.90
  R2 O-init / ours: 0.876 [0.795, 0.962] n 139 NEAR | light 0.91; moderate 0.82; strong 0.90
  RI O-init / IAE: 1.672 [1.447, 1.968] n 139  | light 2.06; moderate 1.55; strong 1.40
  RE ours / IAE: 1.912 [1.712, 2.186] n 139  | light 2.38; moderate 1.82; strong 1.61
  RF O-full / O-init: 4.584 [3.966, 5.180] n 139 FW-2 | light 4.07; moderate 4.62; strong 5.29
S W 20 (own bound x one c, cross-fitted; 90 % interval): mean m / lost e2cm5 99 / 2, iaer1005 78 / 2, vb5 78 / 4, e0p_def 77 / 4, e2oi5 75 / 12, e2of5 278 / 6
  e2cm5 / iaer1005: 1.265 [1.194, 1.373]
  e2oi5 / iaer1005: 0.964 [0.858, 1.158]
  e2oi5 / e2cm5: 0.762 [0.691, 0.894]
  e2of5 / e2oi5: 3.693 [3.027, 4.844]
  share of the possible gain over IAE that ours already has (log scale): nan
S W 50 (own bound x one c, cross-fitted; 90 % interval): mean m / lost e2cm5 184 / 6, iaer1005 113 / 5, vb5 114 / 4, e0p_def 116 / 4, e2oi5 144 / 9, e2of5 479 / 9
  e2cm5 / iaer1005: 1.628 [1.481, 1.881]
  e2oi5 / iaer1005: 1.272 [1.034, 1.498]
  e2oi5 / e2cm5: 0.781 [0.632, 0.893]
  e2of5 / e2oi5: 3.328 [2.894, 4.412]
  share of the possible gain over IAE that ours already has (log scale): 2.03
```

**Reading by the fixed rules of 7.5.** R2 (O-init / ours) = 0.858 [0.807, 0.914] <= 1: the oracle is not a bound. STOP; the printed labels TIGHT / NEAR and the share say nothing here and are not used.
How far `e2cm5` is from the best possible stays UNKNOWN. The ratios between real flyers are not affected (`e2cm5` / `iaer1005` 1.265 [1.194, 1.373] at W 20, in-sample dev, as V5).

## 3. Why (read-only diagnosis, no new flight on GitHub, nothing in the repo's estimators changed; `analysis/diag_c0/`)

**On the 139 real c0d flights (1 Hz logs):**

| time after the entry | 5 s | 10 s | 15 s | 20 s | 30 s | 60 s |
|---|---|---|---|---|---|---|
| position error growth, median, `e2cm5` [m] | 0.41 | 1.52 | 2.74 | 4.59 | 7.73 | 19.99 |
| the same, O-init | 0.35 | 1.34 | 2.94 | 5.69 | 9.89 | 25.21 |
| rms (error / own sigma), `e2cm5` | 0.97 | 0.87 | 0.89 | 0.87 | 0.94 | 1.00 |
| the same, O-init | 0.89 | 1.17 | 1.50 | 1.74 | 1.77 | 1.68 |

- O-init starts at 0 m and is better for about 10 s, then drifts faster than `e2cm5`, and its own bound is too small by a factor of about 1.7.
- Its velocity error over 10-20 s follows its wind-estimate error: correlation 0.92, slope 0.87 (`e2cm5`: 0.52, 0.32). The true wind is read from O-full (it holds the truth wind) on the same segment.
- The true wind moves by about 1.0 m/s (median) within the first 10 s.

**On 4 recorded sensor streams (mechanics seeds 92834-92837, Dryden wind, no replayed vibration, 20 s, Octave; replay with one change at a time), position error at 15 s [m]:**

| variant | 92834 | 92835 | 92836 | 92837 |
|---|---|---|---|---|
| `e2cm5` | 6.8 | 6.1 | 6.2 | 9.0 |
| O-init as flown | 10.5 | 6.0 | 5.2 | 7.9 |
| O-init, drag measurement off | 1.1 | 1.1 | 3.0 | 7.4 |
| O-init, wind process noise x 3 | 2.8 | 2.0 | 2.9 | 6.0 |
| O-init, best constant bias | 10.6 | 5.2 | 4.7 | 8.0 |

- **Cause:** O-init is told the state, the wind and the drag law with almost zero variance, but keeps the wind law of the flight. When the true wind moves faster than that law expects, the drag measurement (velocity minus wind)
  is still taken as almost exact, so the filter moves its (correct) velocity after its (now wrong) wind. A perfect start in a filter with a wrong noise model is not an upper bound. The link is shown on all 139 flights; which setting removes it, only on the 4 streams.
- **Refuted:** the momentary scale-factor term `Sg om` in the gyro bias handed to the oracle (removing it changes 10-20 s errors by at most 0.7 m on 3 seeds).
- **Correction:** the earlier note that the growth on these 4 seeds was accelerometer noise was wrong; it is this mechanism.

## 4. Open (user)
A. Repair the oracle once: it may know everything, so it also gets the best setting of a small fixed family (drag measurement on / off, wind noise x 1 / x 3), chosen as the family member that flies farthest; written before the run; fly only the new oracle flyers on the same 139 segments.
   If it still does not beat ours, the paper makes no ceiling claim.
B. Drop the ceiling and go on with the S8 criteria (fixed-distance and wind-std rivals, condition changes).
