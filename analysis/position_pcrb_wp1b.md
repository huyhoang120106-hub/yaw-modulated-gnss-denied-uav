# WP1b: position PCRB, and WP1b-sourced

Posterior CRB only: no Monte Carlo, no estimator change, Gate 2 unchanged. WP1 is
not reclassified.

The criterion is `analysis/decision_criterion_wp1b.md`, committed before any result
(b419b3d) and unchanged since. WP1b-sourced uses the same criterion with sourced
parameters (`analysis/wp1bs_params.m`), also committed before computing (1cdfabe).

Numbers come from GNU Octave 8.4. The MATLAB re-run is still to do.

The full tables are produced by:
- `wp1b_tables` → `results/wp1b_tables.md`;
- `wp1bs_tables` → `results/wp1bs_tables.md`.

**Criterion.**
- **Metric:** horizontal position PCRB sqrt(P_NN + P_EE) at t_loss + 60 s.
- **Classes:** STRONG ≤ 15 m, USEFUL ≤ 30 m, WEAK otherwise.
- **Feasibility:** an infeasible trajectory cannot be STRONG.
- **External aids:** the uplink and UWB are labelled external information.
- **Reported alongside:** the PCRB at +120 s and the tilt CRB.

**T_safe.** PLAN.md defines it as "the time when the bound exceeds the corridor
width". Here the bound is the position PCRB alone, with no FTE, because a CRB study
has no controller. It is given two ways:
- the RMS bound;
- the 95 % bound, 2.45 × the larger principal std.

The corridor half-widths are 5, 15, 30 and 50 m.

## Short answer

| Question | WP1b (q_bg scaling, ASSUMPTION levels) | WP1b-sourced (G0 main, G1, G2; P1 and P2) | Changes? |
|---|---|---|---|
| STRONG (≤ 15 m at 60 s) **without external aid**? | No trajectory, at any q_bg level. | No trajectory, at any IMU level, on any platform. | **No (holds)** |
| USEFUL without aid? | Only with q_bg cut to 25 % or 10 %: sweeps, circle and figure-eight at 25–30 m. At 100 % everything is WEAK (38–48 m). | **G0 (main): everything WEAK** (40–55 m, P1 and P2). G1: 5 of 6 trajectories USEFUL (24–30 m). G2 = WP1b at 100 %. | **Yes.** The "residual drift" optimism of WP1b is not supported by the main sourced IMU. The G0 accelerometer bias random walk (6e-3 m/s²/√s, the RotorS ADIS16448 value) outweighs its lower gyro drift. |
| Wind uplink at the vehicle (r = 0) | STRONG everywhere (7–14 m). | STRONG on P1 for all IMU levels (7.5–13 m at G0). On P2 G0 hover it is USEFUL (16.5 m); everything else on P2 is STRONG. | Holds, with one class change: P2 / G0 / hover. |
| Wind uplink at 100 m, 300 m or 1 km | Collapses to near the no-aid value (Davenport, ASSUMPTION model). | Same with the IEC 61400-1 coherence (main) and with Davenport (optimistic bound). IEC is 1–3 m worse than Davenport, and no class changes. | **No (holds)** |
| UWB single anchor, 100 m (σ 0.10 m, 2.3 Hz) | not in WP1b | **STRONG on 5 of 6 trajectories**, all IMU levels, P1 and P2 (1.6–12 m at 60 s). Hover is WEAK or USEFUL (18–37 m): one range constrains one axis. | new |
| Platform effect (P1 SK8 ↔ P2 Iris ↔ P3) | P1 only | At hover the three platforms agree within 1 m; on the aggressive curve Iris is 2–7 m worse. Class counts are identical on P1 and P2 except P2 / G0 / hover with uplink. | conclusions **hold on both P1 and P2** |
| G1 τ ∈ {20, 150} s | – | One class change: P2 aggressive, no aid, 30.7 m (WEAK) at τ = 20 s against 29.5 m (USEFUL) at τ = 100 s. It sits on the 30 m threshold. | borderline only |

**Why the airframe hardly matters.** Without an external reference, the position
error is the integral of the ground-velocity error. The drag-aided accelerometer
observes the airspeed, not the ground velocity. The ground velocity minus the wind
(the "off" direction of WP1) is exactly unobservable. The position error is
therefore driven by the unknown absolute wind (gust, wind rate) and by the tilt,
which is limited by the IMU. The drag law changes how well the airspeed is seen,
but not this structure.

This is an interpretation of the numbers: P1, P2 and P3 agree within 1 m at hover.
It also explains why the only aids that help are the ones that measure the
missing quantity: the uplink at the vehicle measures the wind, and UWB measures
position.

## Gyro-drift model actually used (for checking against data)

| level | source | gyro white | constant (turn-on) bias, std | in-run bias | in-run std after 120 s |
|---|---|---|---|---|---|
| G2 (= WP1, WP1b 100 %) | ICM-20689 Table 1: ZRO vs temperature ±0.05 °/s/°C, uniform → /√3, × ΔT = 2 °C (ASSUMPTION), spread over T_out = 120 s | 0.006 °/s/√Hz | 2.89 °/s (±5 °/s uniform) | random walk q_bg = 0.05/√3 × 2/√120 = 0.00527 °/s/√s = 9.20e-5 rad/s/√s | 0.0577 °/s = 208 °/h |
| WP1b 25 % / 10 % | ASSUMPTION (residual after compensation) | 0.006 | 2.89 | 0.25 / 0.1 × q_bg | 52 / 21 °/h |
| **G0 (main)** | RotorS `gazebo_imu_plugin.h` @ cd813b7 = PX4-SITL_gazebo-classic @ 7578114 (ADIS16448 defaults, 2× datasheet) | 2·35/3600 °/√h = 0.0194 °/s/√Hz | 0.5 °/s | Gauss–Markov from zero, driving 2·4/3600 °/h/√s = 3.88e-5 rad/s/√s, τ = 1000 s | 0.023 °/s = 83 °/h |
| G1 | Rudyk et al. 2020, MPU-6050 Allan, B_Z = 0.002449 °/s (worst axis), flat 20–150 s (PROXY) | 0.006 (ICM) | 2.89 (ICM) | Gauss–Markov, σ = 0.00245 °/s stationary, τ = 100 s (20 / 150 s sensitivity) | 0.00245 °/s = 9 °/h |

**Accelerometer at each level.**
- G0: 4e-3 m/s²/√Hz white; Gauss–Markov bias with driving 6e-3 m/s²/√s, τ = 300 s;
  turn-on bias 0.196 m/s².
- G1 and G2: ICM-20689 noise and thermal random walk q_ba, as in WP1.

**Kept at every level (as in WP1).** The Phase 2 accelerometer *model* error,
0.05 m/s² per sample, is an estimator ASSUMPTION, not an IMU value.

**Note on G0.** The PX4 head (807b67b) no longer uses these values. Since 70683dc
(2025-03-06, PR #1065) its defaults follow the IIM42653:
- gyro white noise 8.7e-4 rad/s/√Hz;
- accelerometer white noise 6.4e-3 m/s²/√Hz;
- no bias random walk and no turn-on bias.

G0 is therefore "RotorS, and PX4 before 2025-03"; it is not current PX4 SITL.

**Note on G1.** Rudyk et al. tested 1 h stationary at (22 ± 3) °C. The paper does
not state temperature control, so "temperature-stabilized" is not supported by the
source.

## Results

### Position PCRB 60 / 120 s [m] and class, P1 SK8 (main platform)

From `results/wp1bs_tables.md`, Table S1-P1. The class is at 60 s; U* would mark an
infeasible trajectory.

| trajectory | aid | G0 (main) | G1 | G2 |
|---|---|---|---|---|
| A0 hover | none | 55.2 / 143.3 W | 34.4 / 100.3 W | 48.0 / 128.1 W |
| A0 hover | uplink 0.2 m/s, r = 0 | 13.0 / 26.3 S | 10.3 / 19.6 S | 10.9 / 20.6 S |
| A0 hover | uplink 0.2 m/s, 100 m (IEC) | 48.2 / 103.4 W | 32.2 / 80.5 W | 42.1 / 94.2 W |
| A0 hover | UWB, 100 m | 36.9 / 97.4 W | 18.5 / 59.0 U | 20.4 / 64.5 U |
| M2-60 | none | 39.7 / 112.3 W | 24.4 / 75.8 U | 38.6 / 104.3 W |
| M2-60 | UWB, 100 m | 12.2 / 43.6 S | 9.2 / 26.1 S | 9.2 / 26.5 S |
| circle V4 R20, nose | none | 41.8 / 104.7 W | 24.7 / 74.2 U | 41.4 / 102.8 W |
| circle V4 R20, nose | uplink 0.2 m/s, r = 0 | 9.7 / 17.3 S | 8.0 / 13.1 S | 8.2 / 13.7 S |
| circle V4 R20, nose | uplink 0.2 m/s, 100 m (IEC) | 37.5 / 79.8 W | 23.7 / 62.2 U | 36.4 / 76.0 W |
| circle V4 R20, nose | UWB, 100 m | **5.7 / 6.6 S** | 2.0 / 2.1 S | 2.3 / 2.4 S |
| figure-eight V4 R20, nose | UWB, 100 m | 6.0 / 6.4 S | 2.5 / 2.7 S | 3.0 / 3.3 S |
| aggressive, nose | none | 42.9 / 109.6 W | 26.1 / 79.4 U | 40.2 / 102.6 W |
| aggressive, nose | UWB, 100 m | 2.7 / 31.6 S | 1.6 / 18.4 S | 1.7 / 26.1 S |

- **Aggressive curve with UWB.** It leaves the 200 m UWB range after about 60 s,
  hence the growth to 120 s.
- **Circle and figure-eight with UWB.** They stay within 42 m of the start point, so
  the anchor direction keeps turning. This makes the single range a 2-D fix.
- **Hover with UWB.** The anchor direction never changes, so only one axis is
  bounded.

### Same on P2 PX4 Iris (Table S1-P2)

| trajectory | aid | G0 | G1 | G2 |
|---|---|---|---|---|
| A0 hover | none | 54.5 / 141.9 W | 34.2 / 99.7 W | 48.0 / 128.1 W |
| A0 hover | uplink 0.2 m/s, r = 0 | 16.5 / 37.4 **U** | 12.5 / 27.5 S | 13.4 / 29.2 S |
| circle V4.5 R20, nose | none | 41.2 / 103.1 W | 24.4 / 73.8 U | 41.3 / 102.2 W |
| circle V4.5 R20, nose | UWB, 100 m | 4.6 / 5.9 S | 1.6 / 2.0 S | 1.9 / 2.3 S |
| aggressive, nose | none | 50.0 / 131.9 W | 29.5 / 92.3 U | 42.6 / 113.0 W |

On Iris the trajectory rule picks 4.5 m/s, R = 20 m (bank 24.5°), because its
linear rotor drag tilts it less than SK8.

### Class counts (Table S6; feasible trajectories; STRONG / USEFUL / WEAK)

| set | platform | IMU | no aid | uplink r = 0 | uplink 100 m IEC | uplink 100 m Davenport | UWB 100 m |
|---|---|---|---|---|---|---|---|
| WP1b | P1 | q_bg × 1 | 0 / 0 / 6 | 6 / 0 / 0 | – | 0 / 0 / 6 | – |
| WP1b | P1 | q_bg × 0.25 | 0 / 3 / 3 | 6 / 0 / 0 | – | 0 / 5 / 1 | – |
| WP1b | P1 | q_bg × 0.1 | 0 / 5 / 1 | 6 / 0 / 0 | – | 0 / 5 / 1 | – |
| sourced | P1 | **G0** | 0 / 0 / 6 | 6 / 0 / 0 | 0 / 0 / 6 | 0 / 0 / 6 | 5 / 0 / 1 |
| sourced | P1 | G1 | 0 / 5 / 1 | 6 / 0 / 0 | 0 / 5 / 1 | 0 / 5 / 1 | 5 / 1 / 0 |
| sourced | P1 | G2 | 0 / 0 / 6 | 6 / 0 / 0 | 0 / 0 / 6 | 0 / 0 / 6 | 5 / 1 / 0 |
| sourced | P2 | **G0** | 0 / 0 / 6 | 5 / 1 / 0 | 0 / 0 / 6 | 0 / 0 / 6 | 5 / 0 / 1 |
| sourced | P2 | G1 | 0 / 5 / 1 | 6 / 0 / 0 | 0 / 5 / 1 | 0 / 5 / 1 | 5 / 1 / 0 |
| sourced | P2 | G2 | 0 / 0 / 6 | 6 / 0 / 0 | 0 / 0 / 6 | 0 / 0 / 6 | 5 / 1 / 0 |

### T_safe [s], RMS bound / 95 % bound, at G0 (Table S4; WP1b in Table 7 of `results/wp1b_tables.md`)

| platform | trajectory | aid | w = 5 m | 15 m | 30 m | 50 m |
|---|---|---|---|---|---|---|
| P1 | A0 hover | none | 11 / 5 | 25 / 16 | 39 / 25 | 56 / 36 |
| P1 | A0 hover | uplink 0.2, r = 0 | 20 / 7 | 69 / 35 | Inf / 73 | Inf / Inf |
| P1 | A0 hover | UWB 100 m | 16 / 6 | 33 / 19 | 52 / 29 | 74 / 41 |
| P1 | circle, nose | none | 12 / 5 | 29 / 17 | 47 / 28 | 68 / 39 |
| P1 | circle, nose | uplink 0.2, r = 0 | 25 / 8 | 104 / 45 | Inf / 89 | Inf / Inf |
| P1 | circle, nose | UWB 100 m | 36 / 6 | **Inf / 71** | Inf / Inf | Inf / Inf |
| P1 | aggressive, nose | UWB 100 m | 83 / 57 | 101 / 87 | 118 / 99 | Inf / 111 |
| P2 | A0 hover | none | 11 / 5 | 25 / 16 | 39 / 25 | 56 / 36 |
| P2 | circle, nose | UWB 100 m | 63 / 6 | Inf / Inf | Inf / Inf | Inf / Inf |

For comparison, WP1b (P1, q_bg × 1):
- hover, no aid: 12 / 5, 26 / 15, 43 / 24, 62 / 34;
- hover with uplink at r = 0: 23 / 8, 86 / 40, Inf / 87, Inf / Inf.

"Inf" means within the 120 s analysed.

### Side by side with WP1b (P1)

The full comparison is Table S5 of `results/wp1bs_tables.md`. G2 reproduces WP1b
(q_bg × 1) to the digit, which checks the generalized recursion.

At hover without aid:

| IMU model | position at 60 s |
|---|---|
| WP1b q_bg × 0.25 | 40.1 m |
| WP1b q_bg × 0.1 | 35.9 m |
| G1 (best sourced) | 34.4 m |
| G0 (main) | 55.2 m |

The scaled-drift levels sit between G0 and G1. The best realistic sourced gyro (G1)
is close to the WP1b 10 % level.

## Baseline B3 (Chen & Bai IEKF)

B3 is not implemented: it belongs to Phase 4 in PLAN.md, and running it would be an
estimator and Monte Carlo task, outside WP1b.

What WP1b-sourced does give:
- B3's setting is fixed yaw, hover and no GNSS after t_loss, which is the A0 row.
- The CRB bounds any unbiased estimator, B3 included. So A0 on each platform is the
  best position B3 can reach there: 55 / 54.5 m at 60 s on P1 / P2 at G0.
- The mechanisms are compared with A0 on the same platform in every table.

## Caveats

- **IEC 61400-1.** The values are as given by the user (a = 12, b = 0.12,
  Lc = 5.67·min(60, z)). The standard is not open and was not re-read; the model is
  extrapolated to 20 m altitude.
- **Uplink and range errors as white noise.** The uplink sensor accuracy is white
  per sample, as in WP1. The range-decorrelation term is white-equivalent: it has the
  same zero-frequency PSD with correlation time τ_g.
- **UWB.**
  - Single anchor 100 m East of the t_loss position, on the ground (ASSUMPTION
    geometry).
  - 2.3 Hz (6.9 Hz shared by 3 anchors in [HA18]), σ = 0.10 m.
  - Measurements are dropped beyond 200 m slant range.
  - [HA18] saw valid ranges only to about 160 m in flight; 150 m is also reported.
  - No outliers, no multipath, no NLOS.
- **Iris drag.** The linear coefficient uses the rotor speed at hover thrust. No
  vertical drag, as in the SDF model.
- **P1 inertia** is an ASSUMPTION (±30 %), and the Iris inertia comes from the file.
  Neither enters this CRB: the gyro is an input. So the ±30 % case would give
  identical numbers and was not run.
- **What G0 uses.** All of its values come from the ADIS16448 defaults in the
  RotorS / PX4 plugin. The plugin doubles the datasheet values ("2.0 *"). G0 is used
  as written there, because the user specified the simulator defaults.

## Reproduce

```
matlab -batch "addpath('checks'); add_project_paths; p = params_default(); res = wp1b_run(p, 'results/wp1b.mat'); wp1b_tables(res, 'results/wp1b_tables.md');"
matlab -batch "addpath('checks'); add_project_paths; p = params_default(); res = wp1bs_run(p, 'results/wp1bs.mat', [], 'results/wp1bs_units.mat'); S = load('results/wp1b.mat'); wp1bs_tables(res, S.res, 'results/wp1bs_tables.md');"
matlab -batch "addpath('checks'); add_project_paths; results = runtests({'tests/test_wp1b.m', 'tests/test_wp1bs.m', 'tests/test_bnd.m'})"
```

Run times in Octave on one core:
- WP1b: about 35 min (6 trajectories × 39 runs).
- WP1b-sourced: about 4.5 h (15 units of about 18 min). Split it with `unit_idx` and
  `wp1bs_merge`.

