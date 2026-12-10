# Stage C2 criteria: cruise-leg recalibration and the E0-kd mechanism (2D; dev, then held-out)

Committed before any C2 flight. The smoke runs (`c2smoke_*`, seed 92101, light) only check the code
paths; they are not evaluated.

## Background (`C1.md`)

- A yaw sweep in the GNSS hover does not lengthen the re-entry.
- Releasing the drag scale (E0-kd) gives +7–16 %, replicated with a PARTIAL confirmation. It does so
  with k_d 17–76 % high and a worse wind estimate.
- The re-entry is wind-limited: O1 1.1–1.4 ×, against O2 1.04–1.18 ×.
- Two questions follow:
  1. Is E0-kd's gain a biased-high drag gain, i.e. a design rule, rather than estimation?
  2. Does a recalibration that observes the wind in flight conditions, close to the entry, use the
     wind headroom?

## Arms (`experiments/p2/c2_jobs.m`; same seed and wind for all arms of a class)

| arm | recalibration (40 s with GNSS) | estimator |
|---|---|---|
| S1 | hover, heading held (C1 baseline) | E0-std |
| **S3** | cruise leg: back along the course at 5 m/s, reverse (10 s, zero net displacement), forward at 5 m/s through the hover point into the entry; heading held | E0-std |
| S1-kd | hover | E0-kd (drag scale released at detection, C1) |
| **S3-kd** | cruise leg | E0-kd |
| S1-c13 / S1-c15 | hover | **E0-cons**: E0-std with the estimator's D2 × 1.3 / × 1.5, fixed (`wpn_e0_cons.m`) |
| O1 / O2 / O3 | S1 with the wind / tilt + b_a / all states set to the truth at the entry | headroom only |

About the arms:
- S3 flies the same 40 s with GNSS as S1, flown instead of hovered.
- During the leg the airspeed runs at cruise level against and with the wind, so the drag aiding is
  exercised as in the zone. With E0-kd, k_d becomes observable from the change in airspeed direction.
- × 1.3 is E1b's benign over-estimate. × 1.5 is about E0-kd's k_d at the entry in C1.

## Stack and sets

As C1:
- T_cal = 40 s, W ∈ {20, 50} m, L*_cross of the re-entry;
- light = MoTUS measured, moderate = WFIP2 Dryden;
- infeasible flights dropped and reported.

Sets:
- **dev**: seeds 92101–92140, 2 classes × 40 × 4 flights = 320.
- **confirm**: seeds 94001–94040, only if the dev gate passes.

## Rules (dev; HL of per-seed ratios with 95 % CI, Wilcoxon, at both W)

- **C2-1 cruise leg**: S3 / S1 has its lower bound > 1 at both W in both classes. S3-kd / S1-kd and
  S3-kd / S1 are reported.
- **C2-2 mechanism**: S1-kd / S1-c13 and S1-kd / S1-c15.
  - **"conservative-drag explanation supported"** if, for the better of c13 / c15, S1-kd / S1-c is
    within [0.95, 1.05] or its CI contains 1 at both W in both classes.
  - Otherwise E0-kd's gain is not reproduced by a fixed bias.
- **C2-3 k_d identifiability**: |k_d error| at the entry, S3-kd / S1-kd (paired log ratio). The
  prediction is < 1 with p < 0.05 in both classes: the cruise leg makes k_d observable.
- **C2-4 wind**: wind error at the entry, S3 / S1. The prediction is < 1 (in-flight wind knowledge).
- **Dev gate**:
  - Candidates are S3, S3-kd, S1-c13 and S1-c15. The best is chosen by the median of its four HL
    vs S1.
  - It passes if its lower bound vs S1 is > 1 at both W in both classes.
  - Then it is frozen and confirmed on 94001–94040. Confirm rule as C1: CONFIRMED in both classes,
    PARTIAL in one, else NOT CONFIRMED.

A FAIL is reported with cause hypotheses only.
