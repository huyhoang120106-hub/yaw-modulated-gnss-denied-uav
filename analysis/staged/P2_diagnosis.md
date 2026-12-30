# Diagnosis after P2: the binding limit is the post-loss wind change

Question (user, 2026-11-02): what is the fatal problem behind WP-N, (B), FEJ, the take-off
sweeps, Stage 5b and P2, and where can things improve? Development data only; no criterion
changed.

## The physical limit (computed, `experiments/p2/wind_bound.py`)

After GNSS loss the IMU + drag model measures **airspeed**, not ground speed. Ground speed =
airspeed + wind, and the absolute wind is not observable (PLAN.md already states it). So
even with a perfect IMU, a perfect drag model and the **exact wind at the loss**, the position
drifts by the integral of the wind change after the loss.

On the MoTUS light days (500 random starts, measured 20 Hz wind):

| W | wind-only escape time (median, p25–p75) | L at 5 m/s |
|---|---|---|
| 20 m | **20 s** (12–38 s) | ~100 m |
| 50 m | **44 s** (24–77 s) | ~220 m |

(Same with the 10 s mean wind as reference: 22 s / 49 s.)

## Where the estimators stand against it (P2, light wind, L*_cross medians)

| | W = 20 m | W = 50 m |
|---|---|---|
| E0-std, no recalibration (S0) | 73 m (≈ 15 s) | 117 m (≈ 23 s) |
| with yaw-sweep recalibration (S2, T_cal 40 s) | 66 m | 113 m |
| oracle O3 (perfect wind, tilt, b_a, velocity at entry) | 131 m (≈ 26 s) | 228 m (≈ 46 s) |
| **wind-only limit** | **~100 m (20 s)** | **~220 m (44 s)** |

- **O3 sits at the wind-only limit.** Making every observable state perfect at the entry buys
  nothing beyond what the wind allows.
- E0-std already reaches ~70 % (W 20) and ~50 % (W 50) of the limit. The **whole possible gain
  of any onboard calibration, NN or estimator change is the remaining factor 1.4–2**, and it
  shrinks with the corridor.
- Yaw excitation targets tilt / b_a, which O2 shows is worth only 1.0–1.2 ×; it does lower
  those errors (b_a halved) but cannot touch the wind change, and its end transient costs more
  than it gains.

## Why the earlier attempts failed (same cause)

| attempt | what it tried to improve | why it could not work |
|---|---|---|
| WP-N NN correction | control / wind compensation after loss | the NN has no information on the future wind change either |
| (B) conformal escape time | a less conservative T_esc | the true T is wind-limited; a tighter bound gains ≤ 10 % (M1/M2 ≤ 0.98 × M0b) |
| FEJ | linearisation consistency | changes P, not the error that the wind drives |
| take-off / pre-entry sweeps, P2 S2 | tilt, b_a observability | tilt + b_a are a minor share; the binding term is the wind change |

**Fatal point: the project tried to lengthen a time that is set by the unobservable wind
after the loss, using levers that act only on observable states.**

## Levers that can actually change L*

1. **Speed.** The wind-only time barely depends on the ground speed, so **L* ≈ v · T_wind grows
   about linearly with v**: 14 m/s (v_max, PX4 45° tilt) would give ~2.8 × L* of 5 m/s. This is
   the speed sweep of the P2 criteria, gated on a P2 PASS and therefore not run. Caveats: the
   drag-model error grows with airspeed (CB fit from 6–8.5 m/s winds).
2. **Close the remaining gap 1.4–2 × (E0 → limit)** where it comes from: the O1/O2/O3 split says
   velocity + wind at entry, not tilt / b_a. Candidates: no heading transient at re-entry,
   calibration in forward flight instead of hover, an E0 that is consistent (NEES / dof 4.5
   today, stage 1c) so its velocity and wind covariance are honest.
3. **Make (A) the main result.** The wind-only limit above *is* contribution (A) of PLAN_v3:
   the safe time is set by the wind spectrum and the corridor, and a good estimator reaches
   50–70 % of it. Validating this bound (P4) and the predicted escape time on real logs (P5)
   does not depend on (C) working.
4. **External information is the only way past the limit** (any measurement of ground
   velocity or position: optical flow, terrain, radio). It is outside the IMU + drag scope.

## Method lesson

Every stage built a method before computing the ceiling the method could reach. From now on
each stage computes its oracle / physical bound first (as P2's feasibility check did) and
stops if the bound leaves no room.
