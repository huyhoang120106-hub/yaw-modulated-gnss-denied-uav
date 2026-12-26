# C0e: the repaired oracle is still not a bound; the ceiling is dropped (2026-12-22)

Run 51064494232 (commit 43aff39; MATLAB R2022b), tag `c0e`, 139 dev segments x 4 flyers = 556 flights, evaluated with `c0e_eval.py` as committed before the run (`C0_criteria.md` Section 9).

**Mechanics PASS. Result: NOT A BOUND** at both widths. The best member is the one of the first run (`e2oi5`): R2 = 0.858 [0.807, 0.914] at W 20, 0.876 [0.795, 0.962] at W 50. The three repairs are worse still:

| oracle / ours, L* | W 20 | W 50 |
|---|---|---|
| `e2oxoff5` (no drag measurement) | 0.655 [0.605, 0.705] | 0.460 [0.414, 0.507] |
| `e2oxw25` (wind noise x 2) | 0.812 [0.765, 0.860] | 0.742 [0.678, 0.821] |
| `e2oxw35` (wind noise x 3) | 0.769 [0.721, 0.818] | 0.663 [0.604, 0.730] |

**Consequence, fixed in Section 9 before the run:** the ceiling is dropped. No ceiling, no "share of what is possible" and no physical-limit claim from C0 in the paper. No second repair.
The printed "share" lines are meaningless when the oracle is not a bound and are not used.

## Why the pre-gate passed and the run did not
- VERIFIED in the code: the recorded streams were scripted flights in simulated (Dryden) wind, and `p3n_setup.m` adds the replayed real vibration only on measured segments. The pre-gate therefore had no vibration and no measured wind. Three streams also say little.
- HYPOTHESES, not checked (the stage is closed): (1) replayed vibration and the change of scale-factor error with attitude are not in the bias read at one instant, and a filter told "exactly known" cannot learn them any more;
  (2) with the drag measurement the near-zero covariance trusts the wind model too much (`C0d.md` Section 3).

## What may still be said (dev, descriptive)
- Knowing the state exactly at the loss does not help this family of filters: that knowledge is not what limits the distance.
- The oracle that is also given the FUTURE wind (`e2of5`, run c0d) has a median L* of 791 m against 156 m for ours: what is missing is the wind after the loss, which nobody on board can know.

## Full output
```
M0 PASS: 556 rows for 556 expected flights
M1 PASS: complete, readable, finite log, no setup override: 556 of 556; non-entries {'e2cm5': 0, 'e2oxoff5': 0, 'e2oxw25': 0, 'e2oxw35': 0}
M2 PASS: one read within one GNSS period of the entry, state and wind errors at it <= 1e-06: 417 of 417 entered oracle flights
M3 PASS: O-init read no future wind on 417 of 417; O-full wrote it on every outage step on 0 of 0
M4 PASS: real flights without the oracle block 139 of 139; oracle flights labelled 417 of 417
M5 PASS: the oracles equal e2cm5 until the entry (entry and times exactly; first-loss error and law within relative 1e-09; strapdown base)
M6 PASS: entered share {'e2oxoff5': 1.0, 'e2oxw25': 1.0, 'e2oxw35': 1.0} (>= 0.95); wall <= 3600 s, tilt below the horizontal; median wall per oracle flight 137 s
M7 PASS: export rows 556 for 556 entered flights, L* finite
M8 PASS: workflow tests green on the run commit (--tests-green)
X PASS: e2cm5 has the same L20 and L50 in c0e and c0d (relative 1e-06), so the c0d competitors may be paired
C0e dev mechanics: PASS
L* W 20: median m e2cm5 156, e2oxoff5 120, e2oxw25 146, e2oxw35 133, iaer1005 116, vb5 116, e0p_def 124, e2oi5 148; bound = e2oi5
  R2 bound / ours: 0.858 [0.807, 0.914] n 139 NOT A BOUND
  RI bound / IAE: 1.317 [1.173, 1.492] n 139 
  RE ours / IAE: 1.493 [1.347, 1.695] n 139 
  e2oxoff5 / ours: 0.655 [0.605, 0.705] n 139 
  e2oxw25 / ours: 0.812 [0.765, 0.860] n 139 
  e2oxw35 / ours: 0.769 [0.721, 0.818] n 139 
S W 20 (own bound x one c, cross-fitted; 90 % interval): mean m / lost e2cm5 99 / 2, e2oxoff5 68 / 8, e2oxw25 72 / 7, e2oxw35 71 / 7, iaer1005 78 / 2, vb5 78 / 4, e0p_def 77 / 4, e2oi5 75 / 12; bound = e2oi5
  e2cm5 / iaer1005: 1.265 [1.194, 1.373]
  e2oi5 / iaer1005: 0.964 [0.858, 1.158]
  e2oi5 / e2cm5: 0.762 [0.691, 0.894]
  share of the possible gain over IAE that ours already has, on L* (log scale): 1.46
  share of the possible gain over IAE that ours already has, on S (log scale): nan
L* W 50: median m e2cm5 326, e2oxoff5 166, e2oxw25 237, e2oxw35 209, iaer1005 174, vb5 175, e0p_def 168, e2oi5 286; bound = e2oi5
  R2 bound / ours: 0.876 [0.795, 0.962] n 139 NOT A BOUND
  RI bound / IAE: 1.672 [1.447, 1.968] n 139 
  RE ours / IAE: 1.912 [1.712, 2.186] n 139 
  e2oxoff5 / ours: 0.460 [0.414, 0.507] n 139 
  e2oxw25 / ours: 0.742 [0.678, 0.821] n 139 
  e2oxw35 / ours: 0.663 [0.604, 0.730] n 139 
S W 50 (own bound x one c, cross-fitted; 90 % interval): mean m / lost e2cm5 184 / 6, e2oxoff5 97 / 6, e2oxw25 121 / 10, e2oxw35 105 / 10, iaer1005 113 / 5, vb5 114 / 4, e0p_def 116 / 4, e2oi5 144 / 9; bound = e2oi5
  e2cm5 / iaer1005: 1.628 [1.481, 1.881]
  e2oi5 / iaer1005: 1.272 [1.034, 1.498]
  e2oi5 / e2cm5: 0.781 [0.632, 0.893]
  share of the possible gain over IAE that ours already has, on L* (log scale): 1.26
  share of the possible gain over IAE that ours already has, on S (log scale): 2.03
```
