# Can tilt be separated from wind without GNSS or vision?

Observability analysis only: no Monte Carlo, no estimator. Gate 2 stays FAIL;
no gate, threshold or Phase 2 setting was changed. Numbers below are from
GNU Octave 8.4; the MATLAB R2022b re-run is still to do.

## Short answer

| Claim in the hypothesis | Result |
|---|---|
| The tilt error's horizontal acceleration scales with T; wind drag does not | Correct. This is what lets T3 separate tilt where T1 cannot. |
| The yaw sweep removes b_a | Confirmed. b_a is in the null space of T1 and in none of T2–T4 (exact test: b_a components ≤ 1e-14). The modulation alone (T3) removes b_a too, since the tilt effect scales with T and the bias does not. |
| Thrust modulation removes tilt from the null space | **Structurally yes, except for a turn about the wind (airspeed) axis, which needs a magnetometer.** With the 3-D magnetometer (both dips), the exact test leaves no tilt in the null space of T3 or T4. |
| What is left is the common offset of ground velocity and absolute wind | Structurally yes for T3/T4 with magnetometer: horizontal position (2) + horizontal velocity–wind offset (2). The vertical offset is fixed by the barometer. Without the magnetometer, heading (the whole scene turned about the vertical) also stays, and in a drifting wind so does the wind-axis rotation. |
| Practical value | **Weak.** In a drifting wind with the magnetometer, the magnetometer itself fixes the tilt about magnetic east. That fix is 0.15 mrad with sensor noise only, but in practice it is limited by the field-direction error: the plan's 0–5° gives 0–87 mrad. The tilt about magnetic north is left to the modulation. Over 24 s with sensor noise only, it is bounded at 160 mrad at best (a = 0.2, f = 0.2 Hz, i.e. 1.2 m of vertical motion) and is not separable (> 1 rad) at a = 0.1, f = 0.5 Hz. Against the Phase 2 gust, a = 0.1–0.2 resolves tilt only to about 80–150 mrad. Both are far above the mrad level that matters: 1 mrad gives 18 m of drift in 60 s. |

The constant-wind case (as in Phase 1) is easy: any excitation (sweep or
modulation) fixes tilt, at 0.1–0.2 mrad in 24 s with a sweep. The hard case is
a wind that drifts, because a tilt error looks exactly like a linearly drifting
wind. That is the Phase 2 failure mechanism, and the yaw sweep does not remove it.

## Model and method

**Model.** This is the Phase 1 drag-aided INS (`analysis/obs_f.m`, `obs_h.m`), with states
p, v (NED), q (body→NED, Hamilton), b_a, b_g and wind w. The gyro reading and
the thrust are known inputs. The measurements are the accelerometer (−T/m e3 + drag/m + b_a,
CB quadratic drag D2 = diag(0.36, 0.28, 0.35)), the barometer (−p_D), the q'q
pseudo-measurement and, optionally, the 3-D magnetometer R'B.

**Two wind models.** 'const' (w' = 0) is the model specified for this analysis. 'ramp'
(w' = wd, wd' = 0, 3 more states) is added because it is the simplest drifting wind. With
a constant wind, the tilt cannot hide behind the wind at all. The Phase 2 mechanism
needs a wind that drifts.

**Magnetic field.** B = [cos I cos D; cos I sin D; sin I]. Hanoi (21.028 N,
105.854 E, sea level, 2026.8, WMM2025): dip I = 32.17°, declination D = −1.75°.
The second case uses dip 60° with the Hanoi declination. At the hover point, B lies 30° (Hanoi)
or 48° (60°) from the wind direction.

**Point and manoeuvres.** The hover point is the Phase 1 one: wind [6, 3, 2] m/s (7 m/s),
heading 47°, ground velocity 0, tilt 11.3°, T_trim = 84.08 N (mg = 77.57 N).
- T1: constant thrust, fixed heading.
- T2: constant thrust, alternating sweep ±180° at 30°/s about the thrust axis (as Phase 1).
- T3: T(t) = T_trim (1 + a sin 2πft), a = 0.1, f = 0.5 Hz, fixed heading.
- T4: T3 together with the sweep of T2.

**Tests.**
1. *Lie-derivative rank (symbolic test, exact derivatives)*, `tws_lie.m`. This is the
   observability matrix [H0; H1; …; H9] at the hover point, with the inputs held constant
   as in Phase 1 `obs_symbolic`. The modulated thrust enters through a known exosystem
   (s' = Ωc, c' = −Ωs). The derivatives are exact: they come from a Taylor-mode
   automatic differentiation of the flow, not from finite differences. Order 2 is not
   enough without a magnetometer (13 output rows for 19–22 states). In every case the
   rank stops growing by order 4, and K = 9 shows that it has stopped.
   Checks of this test:
   - it reproduces the Phase 1 symbolic result (case (c): rank 15/19 at order 2);
   - an independent 50-digit Python (mpmath) implementation, itself checked against a SymPy Lie-derivative computation of Phase 1 case (c), gives the same ranks (outside the repo; truth drag in all 24 cases, x = y in T2);
   - the test file `tests/test_tws.m` compares blocks 0 and 1 with finite differences of `obs_h`.

   The test is made at wd = 0, i.e. hovering in a steady wind, so only the manoeuvre
   excites. It uses two drag models:
   - the CB truth (x ≠ y);
   - x = y (Phase 1 drag case 2). With x = y, a yaw about the thrust axis keeps the hover trim, as the trimmed sweep does.

   With x ≠ y, a constant body rate at a fixed tilt is *not* a hover: the vehicle starts
   to drift, and this open-loop drift makes tilt look observable in T2. With x = y,
   the rest directions of T2 match the Gramian's component by component (table 2).
   For the sweep cases the x = y column is therefore the valid one.
2. *Empirical Gramian along the manoeuvre*, `tws_gramian.m` (24 s = one sweep period,
   trimmed hover attitude and thrust at each heading, truth drag, Phase 1 settings).
   Null space: eigenvalues below 1e-12 of the largest (Phase 1 threshold). The gap
   column shows how clear that split is.
3. *Strength*, `tws_tilt_bound.m`: the Cramér–Rao bound of tilt from the
   same Gramian. It uses white sensor noise only:
   - accelerometer 150 µg/√Hz (ICM-20689);
   - barometer 0.3 m at 20 Hz;
   - magnetometer 0.5° at 200 Hz.

   All states are unknown and there is no prior. Position, the horizontal offset and
   (without magnetometer) heading are removed; they carry no tilt. The tilt is
   given about the horizontal *magnetic* north and east axes (declination −1.75°):
   with a magnetometer the weak direction is a turn about B, whose tilt part lies
   along magnetic north. In geographic axes that tilt leaks into tilt_E through
   the declination (tan 1.75° = 3 %), which looks like a separate bound but is not
   one. This bound is a best
   case, with no turbulence.

Null spaces are read in physical coordinates (`tws_null_summary.m`): attitude
as a small world-frame rotation (tilt_N, tilt_E, yaw_D), and
- **pos**: p_N, p_E;
- **off**: ground velocity and wind shifted together;
- **yaw**: the whole scene turned about the vertical;
- **rest**: everything else.

## Results

### Table 1. Rank and null space (n = 19 for constant wind, 22 for the ramp)

Columns: Lie test at wd = 0 for both drag models, the Lie test at a generic wind
rate wd0 (see the note below), and the Gramian. "rest" counts null directions
other than pos / off / yaw.

| case | wind | mag | Lie, truth drag, wd = 0 | Lie, x = y drag, wd = 0 | Lie, truth drag, wd = wd0 | Gramian 24 s, truth drag | gap |
|---|---|---|---|---|---|---|---|
| T1 | const | none | 11/19, null = 2 pos + 2 off + 1 yaw + **3 rest** | 11/19, null = 2 pos + 2 off + 1 yaw + **3 rest** | 11/19, null = 2 pos + 2 off + 1 yaw + **3 rest** | null 8 = 2 pos + 2 off + 1 yaw + **3 rest** | 2e-13 / 5e-08 |
| T1 | const | hanoi | 14/19, null = 2 pos + 2 off + **1 rest** | 14/19, null = 2 pos + 2 off + **1 rest** | 14/19, null = 2 pos + 2 off + **1 rest** | null 5 = 2 pos + 2 off + **1 rest** | 0e+00 / 4e-08 |
| T1 | const | 60 | 14/19, null = 2 pos + 2 off + **1 rest** | 14/19, null = 2 pos + 2 off + **1 rest** | 14/19, null = 2 pos + 2 off + **1 rest** | null 5 = 2 pos + 2 off + **1 rest** | 5e-17 / 4e-08 |
| T1 | ramp | none | 12/22, null = 2 pos + 2 off + 1 yaw + **5 rest** | 12/22, null = 2 pos + 2 off + 1 yaw + **5 rest** | 17/22, null = 2 pos + 2 off + 1 yaw | null 10 = 2 pos + 2 off + 1 yaw + **5 rest** | 6e-14 / 5e-08 |
| T1 | ramp | hanoi | 15/22, null = 2 pos + 2 off + **3 rest** | 15/22, null = 2 pos + 2 off + **3 rest** | 18/22, null = 2 pos + 2 off | null 7 = 2 pos + 2 off + **3 rest** | 1e-16 / 4e-08 |
| T1 | ramp | 60 | 15/22, null = 2 pos + 2 off + **3 rest** | 15/22, null = 2 pos + 2 off + **3 rest** | 18/22, null = 2 pos + 2 off | null 7 = 2 pos + 2 off + **3 rest** | 8e-17 / 4e-08 |
| T2 | const | none | 14/19, null = 2 pos + 2 off + 1 yaw | 14/19, null = 2 pos + 2 off + 1 yaw | 14/19, null = 2 pos + 2 off + 1 yaw | null 5 = 2 pos + 2 off + 1 yaw | 1e-16 / 2e-07 |
| T2 | const | hanoi | 15/19, null = 2 pos + 2 off | 15/19, null = 2 pos + 2 off | 15/19, null = 2 pos + 2 off | null 4 = 2 pos + 2 off | 6e-17 / 2e-07 |
| T2 | const | 60 | 15/19, null = 2 pos + 2 off | 15/19, null = 2 pos + 2 off | 15/19, null = 2 pos + 2 off | null 4 = 2 pos + 2 off | 2e-17 / 2e-07 |
| T2 | ramp | none | 17/22, null = 2 pos + 2 off + 1 yaw | 15/22, null = 2 pos + 2 off + 1 yaw + **2 rest** | 17/22, null = 2 pos + 2 off + 1 yaw | null 7 = 2 pos + 2 off + 1 yaw + **2 rest** | 7e-20 / 2e-07 |
| T2 | ramp | hanoi | 18/22, null = 2 pos + 2 off | 17/22, null = 2 pos + 2 off + **1 rest** | 18/22, null = 2 pos + 2 off | null 5 = 2 pos + 2 off + **1 rest** | 1e-17 / 2e-07 |
| T2 | ramp | 60 | 18/22, null = 2 pos + 2 off | 17/22, null = 2 pos + 2 off + **1 rest** | 18/22, null = 2 pos + 2 off | null 5 = 2 pos + 2 off + **1 rest** | 0e+00 / 2e-07 |
| T3 | const | none | 14/19, null = 2 pos + 2 off + 1 yaw | 14/19, null = 2 pos + 2 off + 1 yaw | 14/19, null = 2 pos + 2 off + 1 yaw | null 5 = 2 pos + 2 off + 1 yaw | 1e-16 / 4e-10 |
| T3 | const | hanoi | 15/19, null = 2 pos + 2 off | 15/19, null = 2 pos + 2 off | 15/19, null = 2 pos + 2 off | null 4 = 2 pos + 2 off | 0e+00 / 8e-10 |
| T3 | const | 60 | 15/19, null = 2 pos + 2 off | 15/19, null = 2 pos + 2 off | 15/19, null = 2 pos + 2 off | null 4 = 2 pos + 2 off | 1e-17 / 1e-09 |
| T3 | ramp | none | 17/22, null = 2 pos + 2 off + 1 yaw | 16/22, null = 2 pos + 2 off + 1 yaw + **1 rest** | 17/22, null = 2 pos + 2 off + 1 yaw | null 6 = 2 pos + 2 off + 1 yaw + **1 rest** | 1e-15 / 1e-12 |
| T3 | ramp | hanoi | 18/22, null = 2 pos + 2 off | 18/22, null = 2 pos + 2 off | 18/22, null = 2 pos + 2 off | null 5 = 2 pos + 2 off + **1 rest** | 4e-13 / 7e-10 |
| T3 | ramp | 60 | 18/22, null = 2 pos + 2 off | 18/22, null = 2 pos + 2 off | 18/22, null = 2 pos + 2 off | null 5 = 2 pos + 2 off + **1 rest** | 3e-13 / 8e-10 |
| T4 | const | none | 14/19, null = 2 pos + 2 off + 1 yaw | 14/19, null = 2 pos + 2 off + 1 yaw | 14/19, null = 2 pos + 2 off + 1 yaw | null 5 = 2 pos + 2 off + 1 yaw | 6e-20 / 2e-07 |
| T4 | const | hanoi | 15/19, null = 2 pos + 2 off | 15/19, null = 2 pos + 2 off | 15/19, null = 2 pos + 2 off | null 4 = 2 pos + 2 off | 2e-17 / 2e-07 |
| T4 | const | 60 | 15/19, null = 2 pos + 2 off | 15/19, null = 2 pos + 2 off | 15/19, null = 2 pos + 2 off | null 4 = 2 pos + 2 off | 0e+00 / 2e-07 |
| T4 | ramp | none | 17/22, null = 2 pos + 2 off + 1 yaw | 16/22, null = 2 pos + 2 off + 1 yaw + **1 rest** | 17/22, null = 2 pos + 2 off + 1 yaw | null 6 = 2 pos + 2 off + 1 yaw + **1 rest** | 1e-13 / 4e-12 |
| T4 | ramp | hanoi | 18/22, null = 2 pos + 2 off | 18/22, null = 2 pos + 2 off | 18/22, null = 2 pos + 2 off | null 4 = 2 pos + 2 off | 1e-17 / 1e-12 |
| T4 | ramp | 60 | 18/22, null = 2 pos + 2 off | 18/22, null = 2 pos + 2 off | 18/22, null = 2 pos + 2 off | null 5 = 2 pos + 2 off + **1 rest** | 1e-12 / 2e-07 |

Reading:
- **T1** (nothing excites). With a constant wind and the magnetometer, one
  direction is left: the accelerometer bias absorbs a change of airspeed
  (b_a with v − w and w_D, a little tilt). Without magnetometer there are
  three, mixing b_a, the airspeed, b_g_z, heading and tilt. A drifting wind adds the three wind-rate states to these mixtures
  (3 rest with magnetometer, 5 without).
- **T2** (sweep). b_a leaves the null space; a constant wind is then fully
  separated. In a drifting wind, tilt stays tied to the wind ramp (table 2):
  - without magnetometer, two directions, tilt_N ↔ wd_E and tilt_E ↔ wd_N, with
    wd = g · tilt (0.102 rad per m/s²);
  - with magnetometer, one direction: a rotation about the field vector B,
    which the magnetometer cannot see, whose tilt part is tied to the wind ramp.
    For Hanoi it is mostly tilt_N with yaw/tilt = tan 32°; for 60°, tan 60°.

  The sweep cannot separate them because both the tilt error and the wind ramp
  are fixed in the world frame, and turning the body changes neither.
- **T3** (modulation). The tilt error now produces a velocity error with an
  oscillating part (g a δθ/2πf) cos 2πft, which a ramp cannot follow. With the
  magnetometer, no tilt is left in the null space (Lie, both drag models). The
  Gramian still lists the turn about B, at 4e-13 of the largest eigenvalue:
  separable in principle, but weakly (table 3).
  Without it, one direction is left (x = y drag; Gramian with the truth drag): a
  **rotation of the whole flight about the airspeed (wind) axis plus a wind ramp
  g·tilt**. Its tilt_N : tilt_E : yaw_D = 6 : 3 : 2 is the wind vector [6, 3, 2].
  - Why it survives: rotating attitude, thrust oscillation and airspeed together
    about the airspeed axis leaves the body-frame airspeed unchanged, so the
    drag, thrust and accelerometer readings do not change. The vehicle's own
    response to the modulation is rotated with it.
  - Only gravity notices, as a constant horizontal acceleration error, and a
    wind ramp absorbs exactly that.
  - CB's asymmetric drag breaks this symmetry only through second-order effects:
    the exact test sees it, but the Gramian eigenvalue is 1e-15 of the largest.
  - The magnetometer breaks it, since B is not along the wind.
- **T4** (both). Same as T3: the sweep adds nothing to the tilt question. With the magnetometer, the
  structural null space is exactly pos + off. The Gramian with the 60° field still
  shows the rotation about B at 1e-12 of the largest eigenvalue. This is the same weak
  direction as in T3; the 1e-12 threshold happens to split it differently for
  Hanoi and 60°.

Note on the generic point: at a wind rate wd0 ≠ 0, the exact test finds tilt
observable even in T1. The information comes from the curvature of the
quadratic drag as the airspeed changes. That is a property of the wind, not of
the manoeuvre, and it is very weak (smallest kept singular value ~1e-4 of the
largest), so it is not used for the conclusions.

### Table 2. What the remaining directions are (drifting wind)

Largest components in physical units (rad, m/s, m/s²), scaled so the largest is 1.

| case | wind | mag | test | rest direction (largest components, scaled to 1) |
|---|---|---|---|---|
| T2 | ramp | none | Lie x=y wd=0 | -1.000 wd_E, -0.708 w_D, -0.657 wd_N, -0.102 tilt_N, -0.094 v_N, +0.094 w_N, +0.067 tilt_E, +0.048 w_E, -0.048 v_E |
| T2 | ramp | none | Lie x=y wd=0 | -1.000 wd_N, +0.904 wd_E, -0.335 w_D, +0.102 tilt_E, +0.092 tilt_N, -0.045 v_N, +0.045 w_N, +0.038 yaw_D, +0.021 w_E |
| T2 | ramp | none | Gramian | -1.000 wd_N, -0.626 w_D, +0.102 tilt_E, +0.084 w_N, -0.084 v_N, -0.046 wd_E, +0.041 w_E, -0.041 v_E, +0.012 yaw_D |
| T2 | ramp | none | Gramian | -1.000 wd_E, -0.199 w_D, +0.176 wd_N, -0.102 tilt_N, -0.029 yaw_D, +0.026 w_N, -0.026 v_N, -0.018 tilt_E, +0.014 w_E |
| T2 | ramp | hanoi | Lie x=y wd=0 | -1.000 wd_E, -0.325 w_D, -0.102 tilt_N, +0.099 w_N, -0.099 v_N, -0.091 w_E, +0.091 v_E, -0.064 yaw_D, -0.031 wd_N |
| T2 | ramp | hanoi | Gramian | -1.000 wd_E, -0.325 w_D, -0.102 tilt_N, +0.099 w_N, -0.099 v_N, +0.091 v_E, -0.091 w_E, -0.064 yaw_D, -0.031 wd_N |
| T2 | ramp | 60 | Lie x=y wd=0 | +1.000 wd_E, -0.428 v_E, +0.428 w_E, +0.325 w_D, -0.268 w_N, +0.268 v_N, +0.177 yaw_D, +0.102 tilt_N, +0.031 wd_N |
| T2 | ramp | 60 | Gramian | -1.000 wd_E, +0.428 v_E, -0.428 w_E, -0.325 w_D, +0.268 w_N, -0.268 v_N, -0.177 yaw_D, -0.102 tilt_N, -0.031 wd_N |
| T3 | ramp | none | Lie x=y wd=0 | +1.000 wd_E, -0.500 wd_N, +0.102 tilt_N, +0.051 tilt_E, +0.034 yaw_D, +0.001 v_E, -0.001 w_E |
| T3 | ramp | none | Gramian | -1.000 wd_E, +0.575 wd_N, -0.102 tilt_N, -0.059 tilt_E, +0.046 w_D, -0.035 yaw_D, +0.007 v_N, -0.007 w_N, +0.002 v_E |
| T3 | ramp | hanoi | Gramian | -1.000 wd_E, -0.324 w_D, -0.102 tilt_N, +0.099 w_N, -0.099 v_N, -0.091 w_E, +0.091 v_E, -0.064 yaw_D, -0.030 wd_N |
| T3 | ramp | 60 | Gramian | +1.000 wd_E, -0.428 v_E, +0.428 w_E, +0.324 w_D, -0.268 w_N, +0.268 v_N, +0.177 yaw_D, +0.102 tilt_N, +0.030 wd_N |
| T4 | ramp | none | Lie x=y wd=0 | -1.000 wd_E, +0.500 wd_N, -0.102 tilt_N, -0.051 tilt_E, -0.034 yaw_D, -0.001 v_E, +0.001 w_E |
| T4 | ramp | none | Gramian | +1.000 wd_E, -0.524 wd_N, +0.102 tilt_N, +0.053 tilt_E, +0.034 yaw_D, -0.015 w_D, +0.003 w_N, -0.003 v_N |
| T4 | ramp | 60 | Gramian | -1.000 wd_E, +0.428 v_E, -0.428 w_E, -0.324 w_D, -0.268 v_N, +0.268 w_N, -0.177 yaw_D, -0.102 tilt_N, -0.031 wd_N |

### Table 3. How strongly is tilt fixed? Cramér–Rao bound over 24 s (Gramian, truth drag, sensor noise only)

"not separable" = bound above 1 rad. Tilt about the horizontal magnetic north /
east axes (see Method).

| case | wind | mag | sigma tilt about magnetic north [mrad] | sigma tilt about magnetic east [mrad] |
|---|---|---|---|---|
| T1 | const | none | not separable | not separable |
| T1 | const | hanoi | not separable | 0.145 |
| T1 | const | 60 | not separable | 0.145 |
| T1 | ramp | none | not separable | not separable |
| T1 | ramp | hanoi | not separable | 0.145 |
| T1 | ramp | 60 | not separable | 0.145 |
| T2 | const | none | 0.186 | 0.139 |
| T2 | const | hanoi | 0.118 | 0.0941 |
| T2 | const | 60 | 0.137 | 0.104 |
| T2 | ramp | none | not separable | not separable |
| T2 | ramp | hanoi | not separable | 0.148 |
| T2 | ramp | 60 | not separable | 0.153 |
| T3 | const | none | 43.1 | 23.4 |
| T3 | const | hanoi | 2.08 | 0.144 |
| T3 | const | 60 | 2.08 | 0.144 |
| T3 | ramp | none | not separable | not separable |
| T3 | ramp | hanoi | not separable | 0.145 |
| T3 | ramp | 60 | not separable | 0.145 |
| T4 | const | none | 0.186 | 0.139 |
| T4 | const | hanoi | 0.117 | 0.0941 |
| T4 | const | 60 | 0.136 | 0.104 |
| T4 | ramp | none | not separable | not separable |
| T4 | ramp | hanoi | not separable | 0.148 |
| T4 | ramp | 60 | not separable | 0.153 |

Reading:
- Constant wind: the sweep fixes tilt to 0.1–0.2 mrad in 24 s with or without
  the magnetometer. The modulation alone reaches 2 mrad about magnetic north
  with the magnetometer (which fixes the other axis), and 20–45 mrad without.
- Drifting wind without magnetometer: not separable in any case.
- Drifting wind, with the magnetometer: in every case the magnetometer alone
  fixes the tilt about magnetic east (0.15 mrad, sensor noise only; in practice
  the field-direction error sets this, see Caveats). The tilt about magnetic
  north (the horizontal part of a turn about B) is not separable in T1 and T2,
  and in T3/T4 it is left to the modulation: it is still not separable at
  a = 0.1, f = 0.5 Hz in 24 s (1.69 rad).
- The magnetic-north bound does not depend on the dip. A one-off check (not in
  `tws_run`) at 10°, 32°, 60° and 80° gave 1.69 rad each (geographic tilt_N),
  and a 100 times noisier magnetometer barely changes it. The magnetometer fixes everything except the
  turn about B, the tilt part of that turn always points along magnetic north,
  and the modulation's information about this tilt does not depend on how much
  yaw comes with it.
- Without magnetometer, T3/T4: not separable (the wind-axis rotation;
  the exact zero of x = y drag is only weakly broken by CB's x ≠ y).

### Table 4. T4 in a drifting wind: tilt bound (magnetic north / east, mrad) over the modulation depth and frequency

| a | f [Hz] | T4 ramp mag none: sigma tilt about mag. north / east [mrad] | mag hanoi | mag 60 |
|---|---|---|---|---|
| 0.1 | 0.2 | 497 / 291 | 330 / 0.148 | 330 / 0.153 |
| 0.1 | 0.5 | not separable / not separable | not separable / 0.148 | not separable / 0.153 |
| 0.1 | 1.0 | not separable / not separable | not separable / 0.148 | not separable / 0.153 |
| 0.2 | 0.2 | 238 / 141 | 161 / 0.148 | 161 / 0.153 |
| 0.2 | 0.5 | not separable / not separable | 843 / 0.148 | 843 / 0.153 |
| 0.2 | 1.0 | not separable / not separable | not separable / 0.148 | not separable / 0.153 |

Reading:
- With the magnetometer, the magnetic-east tilt stays at 0.15 mrad whatever
  the modulation; the magnetometer fixes it.
- The magnetic-north tilt improves with depth and at lower frequency:
  - 330 mrad (a = 0.1) and 160 mrad (a = 0.2) at 0.2 Hz;
  - 840 mrad at a = 0.2, 0.5 Hz;
  - above 1 rad otherwise.
- From 0.5 to 0.2 Hz the bound falls faster than the signal g a/(2πf) grows
  (5× against 2.5×). The price is the vertical motion of table 5: 0.6–1.2 m
  at 0.2 Hz.
- Without the magnetometer: 240–500 mrad at 0.2 Hz, not separable otherwise.
- The two dips give the same magnetic-north bound (see table 3).

### Table 5. Cost of the modulation and a gust check

| a | f [Hz] | vertical displacement [m] | vertical speed [m/s] | horizontal displacement [m] | airspeed signal per mrad [mm/s] | gust-limited sigma tilt [mrad] |
|---|---|---|---|---|---|---|
| 0.1 | 0.2 | 0.621 | 0.780 | 0.124 | 0.78 | 153 |
| 0.1 | 0.5 | 0.099 | 0.312 | 0.020 | 0.31 | 153 |
| 0.1 | 1.0 | 0.025 | 0.156 | 0.005 | 0.16 | 153 |
| 0.2 | 0.2 | 1.242 | 1.561 | 0.248 | 1.56 | 77 |
| 0.2 | 0.5 | 0.199 | 0.624 | 0.040 | 0.62 | 77 |
| 0.2 | 1.0 | 0.050 | 0.312 | 0.010 | 0.31 | 77 |

- The vertical displacement amplitude is a g/(2πf)², from the extra vertical
  acceleration a·T_trim·cos(tilt)/m = a g. It assumes open loop and neglects
  drag damping. The horizontal displacement is the same motion along the 11.3°
  tilt (× tan 11.3° = 0.2).
  An altitude-hold loop cannot remove this motion without removing the excitation:
  the modulation *is* a vertical acceleration.
- Signal: a tilt error of 1 mrad shows up only as an airspeed oscillation of
  g a/(2πf) per rad, that is 0.16–1.6 mm/s.
- Gust check (analytic, no simulation): the Phase 2 OU gust (σ = 1.5 m/s,
  τ = 16.6 s) has, over 24 s at frequency f, an in-phase content of
  √(G(f)/T), with G the one-sided PSD. Divided by the signal, this is the
  resolution in the last column. At these f the gust PSD falls as 1/f² and the
  signal as 1/f, so the resolution depends on a only: about 150 mrad at
  a = 0.1 and 75 mrad at a = 0.2.

## What this means for the method

Neither the yaw sweep nor a thrust modulation of a ≤ 0.2 makes tilt separable
from a drifting wind to the mrad level that matters for 60 s of dead reckoning
(1 mrad ≈ 18 m), with on-board sensors only. The magnetometer adds one tilt axis, to the accuracy of the field
direction. This is reported for the supervisor's decision; no method or
threshold was changed (CLAUDE.md rule 10).

## Caveats

- The ramp is a deterministic stand-in for a drifting wind. With a stochastic
  wind model, any separation has to beat the wind's own content at f; table 5
  estimates this but does not compute it. The next quantitative step is a bound
  with wind process noise, or the estimator test (not done, as requested).
- The thrust is a known input. Since the INS integrates the *measured* specific
  force, the tilt error scales with the true thrust whatever k_T is. A thrust
  model error would only affect the vertical drag and wind (not modelled).
- The magnetometer bounds assume a perfectly known field direction. A field
  error δ_m (PLAN.md: 0–5°) tilts the measured field and enters the
  magnetic-east tilt one to one: 0–87 mrad. The magnetometer helps the
  tilt–wind question only to that accuracy.
- Gyro noise, bias drift and scale/misalignment are not in the Gramian (they are
  process noise). Gyro geometry errors were mechanism 2 of the Gate 2 diagnostics,
  and they would add to the tilt error during a sweep.
- The point-wise Lie test holds the inputs constant. For the sweep cases it is
  valid with x = y drag only (see Method).
- The window is 24 s. The bounds improve slowly with a longer window, but so does
  the gust content of a drifting wind.

## Reproduce

```
matlab -batch "addpath('checks'); add_project_paths; p = params_default(); res = tws_run(p, 'results/tilt_wind_sep.mat'); tws_tables(res);"
matlab -batch "addpath('checks'); add_project_paths; results = runtests('tests/test_tws.m')"
```

The Lie part takes seconds. The Gramians take about 100 s each in Octave (24
configurations plus 18 for table 4). `tws_run(p, file, case_idx)` runs a subset
of cases, so the work can be split over processes.
Files: `analysis/tws_*.m`, settings with sources in `analysis/tws_params.m`.
