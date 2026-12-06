# Stage 1c: F1 dropped, F2 kept, E0-std frozen

| | |
|---|---|
| configurations and selection rule | `analysis/staged/stage1c_rule.md`, 208dab8, committed before any flight |
| runner | `experiments/wpn/stage1_run.m` |
| checks | `checks/check_stage1.m` (unchanged thresholds), `checks/check_stage1c.m` |
| results | `results/stage1c*.mat` (not in git) |
| platform | Octave 8.4 |

**Flights:** 100. Seeds: set A 92101–92120 and hold-out set B 92121–92140. No v2 test
seed was used.

**Setup, as stage 1:** baseline truth, GNSS on for 600 s, MoTUS v1 days, G1 drift WORST,
heading 1°, N2 with the step 0 fix.

**F1 is dropped and not re-derived (user):** it duplicates the gust state.

## Configurations and stage 1 checks (unchanged)

| config | set | T1.1 | T1.2 | T1.3 | 9-dof NEES median | NIS share in band | b_g within 2σ, x / y / z of 20 | **tilt NEES/dof** | median \|offset\|/σ | max \|offset\|/σ |
|---|---|---|---|---|---|---|---|---|---|---|
| C0 stage 1 E0 | A | FAIL | PASS | FAIL | 50.6 | 95.1 % | 20 / 17 / 17 | **6.47** | 1.74 | 11.0 |
| C0 | B | FAIL | PASS | PASS | 108.2 | 94.9 % | 20 / 18 / 19 | **14.21** | 2.62 | 16.1 |
| **C1 = C0 + F2** | A | FAIL | PASS | FAIL | 26.7 | 95.2 % | 20 / 17 / 17 | **4.48** | 1.44 | 8.6 |
| **C1** | B | FAIL | PASS | FAIL | 51.2 | 95.2 % | 20 / 17 / 19 | **9.96** | 1.98 | 13.5 |
| C2 = C0 + F1 | A | FAIL | PASS | FAIL | 45.2 | 95.6 % | 20 / 12 / 17 | **13.65** | 4.17 | 11.6 |

Bands: T1.1 [7.24, 10.95] (9 dof × 20 / 20); T1.2 [1.22, 2.97].

T1.1 is inside its band at **0.0 %** of the steps in every run. The block NEES/dof
(p / v / tilt / b_g) are:

| run | p | v | tilt | b_g |
|---|---|---|---|---|
| C0 A | 0.88 | 1.00 | 6.51 | 1.06 |
| C0 B | 1.02 | 1.08 | 14.38 | 1.15 |
| C1 A | 0.88 | 0.94 | 4.54 | 1.07 |
| C1 B | 1.02 | 0.99 | 9.97 | 1.22 |
| C2 A | 0.89 | 0.92 | 13.31 | 1.64 |

**Per-seed fixed tilt offset |offset|/σ** (after the sweep, t > 53 s):

| run | seeds | values |
|---|---|---|
| C0 A | 92101–92110 | 3.2 0.7 1.2 2.3 0.5 1.3 11.0 1.1 1.6 4.4 |
| C0 A | 92111–92120 | 1.2 2.9 2.4 2.7 1.8 0.8 3.5 2.6 1.7 0.7 |
| C0 B | 92121–92130 | 7.7 0.6 1.8 3.1 8.8 16.0 1.5 5.4 2.9 6.3 |
| C0 B | 92131–92140 | 1.0 0.8 3.0 3.1 1.2 2.3 1.3 3.0 2.2 1.4 |
| C1 A | 92101–92110 | 3.0 0.7 0.7 1.8 0.5 1.1 8.6 1.0 1.2 4.2 |
| C1 A | 92111–92120 | 0.9 2.6 1.7 2.5 1.5 0.6 3.3 2.1 1.4 0.6 |
| C1 B | 92121–92130 | 7.3 0.5 1.3 2.8 6.9 13.5 1.2 4.4 2.8 3.9 |
| C1 B | 92131–92140 | 0.7 0.7 2.7 1.7 1.0 2.1 1.1 2.0 1.9 1.3 |
| C2 A | 92101–92110 | 1.5 4.0 7.8 4.5 4.3 2.3 6.6 2.6 3.6 11.6 |
| C2 A | 92111–92120 | 8.9 4.8 5.7 5.2 1.1 0.6 7.6 3.3 1.2 3.7 |

**Further results:**
- **F1 is confirmed as the culprit.** C2 (F1 alone) gives a tilt NEES/dof of 13.65 on
  set A. The stage 1b E0 (F1 + F2) gave 13.33.
- **F2 helps a little.** It lowers tilt NEES/dof by 31 % on A (6.47 → 4.48) and by 30 % on
  B (14.21 → 9.96). It also shrinks every per-seed offset, for example 92107 from 11.0 to
  8.6σ and 92126 from 16.0 to 13.5σ.
- **Set B is worse than set A for both configurations**, by about ×2.2. It has larger
  outliers: 92126 at 16σ, 92125 at 8.8σ, 92121 at 7.7σ (C0).
- **Reproduction:** C0 on set A reproduces stage 1 exactly, in every logged field.

## Selection (committed rule)

| | C0 | C1 | lower |
|---|---|---|---|
| tilt NEES/dof, set A | 6.47 | 4.48 | **C1** |
| tilt NEES/dof, set B | 14.21 | 9.96 | C1: **ordering confirmed** |

**E0-std = C1:** the stage 1 E0 plus the F2 Schmidt consider states. Those are the
accelerometer S_xx, S_xy, S_yx, S_yy on the horizontal specific force and the gyro S_xx,
S_xy, S_yx, S_yy on the x / y rates, each with prior 0.02/√3 ([ICM]). F1 is inert (std 0).

| freeze | |
|---|---|
| definition | `experiments/wpn/wpn_e0_std.m`, used with `opt = wpn_e0_std(opt, sk8_px4_params(p), wpn_params(p))` |
| commit | **87b4e697d732e0caaadfeb4b56c4699a3dc6e5a3** |
| tag | annotated tag **`e0-std`** on that commit. Created locally; **pushing the tag was refused (HTTP 403)**. The branch push succeeded, so the commit is on `origin/claude/modest-euler-f9qmgh`. The tag must be pushed or created on GitHub by you. |

**Blob hashes (git hash-object) at the freeze:**

| file | hash |
|---|---|
| `estimator/wps_ekf_step_aug.m` | 95200b00e3c134e2d10ef6551255768b660369af |
| `estimator/wps_ekf_consts_aug.m` | d7f332e7dff1a1e66af4f1b5526e8bac87f31174 |
| `estimator/wps_ekf_step.m` | 6ce2285efbc1431cd15bba1616878246fda275f7 |
| `experiments/wpn/wpn_e0_std.m` | 2cfbb222af4a40b5a062c577761a455f6b7c65c5 |
| `experiments/wpn/wpn_simulate.m` | 821444ce6f2f5fe2ed2bfff15a3dff714704eeb5 |
| `config/sk8_px4_params.m` | be1b9712d34027c6d7a01856195142434d8a58bd |

## E0-std consistency as measured (GNSS on, 600 s)

| | set A | set B |
|---|---|---|
| **T1.1 NEES (9 dof)** | **FAIL**: 0.0 % in band, median 26.7 (band 7.24–10.95) | **FAIL**: 0.0 %, median 51.2 |
| T1.2 NIS | PASS: 95.2 % | PASS: 95.2 % |
| T1.3 b_g within 2σ at 100 s | **FAIL**: 20 / 17 / 17 | **FAIL**: 20 / 17 / 19 |
| tilt NEES/dof | 4.48 | 9.96 |

**The T1.1 FAIL stands.**
- E0-std is consistent in position, velocity, gyro bias and GNSS innovations.
- Its tilt is overconfident by about a factor of 2 (A) to 3 (B) in standard deviation.
- What remains, from stage 1a: the 20 Hz turbulence (not modelled, F1 dropped) and a
  residual of about ×2 that was not identified.
- Downstream results that use E0-std's covariance (χ² escape time, NEES-based bounds)
  inherit this tilt overconfidence.

**Stopped after stage 1c.**
