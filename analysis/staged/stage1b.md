# Stage 1b: F1 (coloured accelerometer-model error) and F2 (scale / cross-axis consider states)

**Result: FAIL on both sets.**
- T1.1 FAIL, T1.2 PASS, T1.3 FAIL on set A and on hold-out set B.
- The fixed E0 is *less* consistent than the stage 1 E0. As instructed, there is no
  further fix; only the D5–D7 diagnosis on set A was run.

| | |
|---|---|
| derivation and values | `analysis/staged/stage1b_derivation.md`, 9177d42, committed before any stage 1b flight |
| runner | `experiments/wpn/stage1_run.m` |
| checks | `checks/check_stage1.m` (thresholds unchanged), `checks/check_stage1b.m` |
| results | `results/stage1b_*.mat` (not in git) |
| platform | Octave 8.4 |

**Flights:**
- 140 flights, each as in stage 1: GNSS on for 600 s, MoTUS v1 days, G1 drift WORST,
  heading 1°, N2 with the step 0 fix.
- The E0 now has F1 (σ_a = 0.551 / 0.429 m/s², τ_a = 8.04 s) and F2 (8 consider states,
  σ = 0.02/√3).
- Seeds: development 92101–92140 and 92151–92190. No v2 test seed (93201–93400) was used.

## Stage 1 checks, unchanged (`check_stage1.m`, same thresholds)

| check | set A (92101–92120) | set B, hold-out (92121–92140) | stage 1 (set A, old E0) |
|---|---|---|---|
| T1.1 NEES 9 dof, share in [7.24, 10.95] | **0.0 %**, median 42.9: **FAIL** | **0.0 %**, median 84.5: **FAIL** | 0.0 %, median 50.6 |
| NEES/dof per block: p / v / tilt / b_g | 0.89 / 0.91 / **12.97** / 1.63 | 1.05 / 1.24 / **24.60** / 2.26 | 0.88 / 1.00 / 6.51 / 1.06 |
| T1.2 NIS, share in [1.22, 2.97] | 95.6 %: PASS | 94.9 %: PASS | 95.1 % |
| T1.3 b_g within 2σ at 100 s (x / y / z of 20) | 20 / **13** / 17: **FAIL** | 18 / **8** / 19: **FAIL** | 20 / 17 / 17 |

## Tilt NEES/dof and per-seed fixed tilt offset

- **Tilt NEES/dof:** the median over t > 30 s of the seed-mean tilt NEES / 2.
- **Offset:** the time mean of the tilt error after the sweeps, over the time-mean tilt σ.

| | tilt NEES/dof | median \|offset\|/σ | max \|offset\|/σ |
|---|---|---|---|
| stage 1 E0, set A (stage 1a D0) | 6.47 | 1.74 | 11.0 |
| **stage 1b E0, set A** | **13.33** | **4.15** | 11.4 |
| **stage 1b E0, set B** | **24.04** | **5.49** | 14.7 |

**Per-seed |offset|/σ:**

| set | values |
|---|---|
| A, 92101–92110 | 1.5, 4.0, 7.7, 4.4, 4.3, 2.4, 6.4, 2.6, 3.6, 11.4 |
| A, 92111–92120 | 8.6, 4.8, 5.6, 5.1, 1.0, 0.6, 7.5, 3.3, 1.1, 3.8 |
| B, 92121–92130 | 3.0, 2.5, 9.1, 10.6, 6.8, 4.0, 1.0, 2.7, 6.4, 12.0 |
| B, 92131–92140 | 7.1, 0.6, 4.3, 11.1, 3.8, 0.5, 4.5, 10.9, 7.7, 14.7 |

**Error against σ, set A, after the sweeps:**

| | tilt error RMS N / E | tilt σ | gyro-bias error RMS x / y / z | b_g σ |
|---|---|---|---|---|
| stage 1 E0 | 11.0 / 8.2 mrad | 3.9 / 3.8 mrad | 0.021 / 0.021 / 0.013 °/s | 0.021 / 0.021 / 0.012 °/s |
| stage 1b E0 | **133.8 / 53.1 mrad** | 25.6 / 18.2 mrad | 0.038 / **0.069** / 0.013 °/s | 0.035 / 0.039 / 0.012 °/s |

**The fix enlarged E0's tilt σ by a factor of about 5–7, but the tilt error by about 6–12
(up to 7.7° RMS).**

## Diagnosis (T1.1 failed): set A, truth D4, stage 1b E0

Truth D4 = no scale / cross-axis errors, 10 s mean wind, exact estimator drag. The F_D4
run on set A was added as the reference for D5 and D6.

| run | N | tilt NEES/dof | 9-dof NEES/dof | T1.1 share in band | median \|offset\|/σ |
|---|---|---|---|---|---|
| F_D4: truth D4 (reference) | 20 | **47.8** | 22.0 | 0.5 % | 8.5 |
| **D5**: F_D4 with the 60 s mean wind | 20 | 69.7 | 34.3 | 0.4 % | 10.3 |
| **D6**: F_D4 with sweeps at 10°/s (two cycles, 5–149 s) | 20 | 36.5 | 17.7 | 0.0 % | 7.7 |
| **D7**: F_D4 on 92151–92190 | 40 | 51.2 | 25.2 | 7.4 % | 8.9 |
| *(stage 1a D4: stage 1 E0, truth D4)* | 20 | *1.91* | *1.57* | | *0.80* |

**Reading:**
1. **With the stage 1b E0, a cleaner truth makes tilt *worse*.**
   - Truth D4 gives 47.8, against 13.3 with the full truth.
   - With the stage 1 E0 the same D4 truth gave 1.91.
   - So the inconsistency is now produced by the stage 1b E0 itself, not by the
     turbulence or the IMU errors it was meant to absorb.
2. **D7 ≈ F_D4** (51.2 on 40 new seeds against 47.8). This is not a sampling effect.
3. **Slow wind (D5) is worse** (69.7) **and slower sweeps (D6) better** (36.5). The tilt
   estimate depends on excitation, as it does when an estimator is on a weakly observable
   ridge.

## Cause hypotheses (not tested, not fixed)

1. **F1 removes the accelerometer's constraint on the drag.**
   - In the 2D model tilt is observed only through v̇ = g θ + R f_d/m. The accelerometer
     measures f_d/m + b_a (+ e_a).
   - With e_a free at σ_a ≈ 0.5 m/s², τ_a 8 s, the accelerometer no longer pins the drag.
     Tilt and wind (drag) are then separated only by the GNSS velocity, the nonlinear
     drag and the heading sweeps.
   - On that nonlinear ridge the EKF's linearized covariance is overconfident. This fits
     reading 3 above and the tilt errors of up to 134 mrad.
2. **F1 is sized for the design wind, not for these flights.**
   - The derivation uses the E0 gust model's V = 7 m/s and σ_u = 1.5 m/s, as instructed.
     The measured segments have mean speeds of 0.85–3.7 m/s and a speed std of
     0.3–1.3 m/s (stage 1a).
   - The drag-map term (D2 V/m) and the band variance (∝ σ_u²) together overstate the
     error by about (7/2.5) × (1.5/0.65) ≈ 6 for a typical seed.
   - An overstated, estimated e_a makes the ridge of hypothesis 1 wider.
3. **e_a competes with b_a and tilt.**
   - Over the 8 s correlation time a body-frame e_a is close to a bias. With the
     heading changing during the sweeps it partly mimics g δθ in the world frame.
   - Three states (b_a, e_a, tilt) now share what two (b_a, tilt) shared before.
   - The y gyro-bias misses (T1.3 y 13 / 8 of 20) follow through the tilt / gyro
     coupling.
4. **(Weaker) F2 alone.**
   - The consider states only enlarge P: their estimates stay at 0, which the test
     checks.
   - They cannot create the larger errors. Their share of the σ increase was not
     separated.

**Not separated in this stage:** F1 and F2 were not run separately, and F1 was not run
with a smaller σ_a or a fixed (consider) e_a, as instructed (no further fix).

**Stopped after stage 1b.**
