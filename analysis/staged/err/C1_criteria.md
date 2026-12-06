# Stage C1 criteria: return – recalibrate – re-enter (2D; dev, then held-out)

Committed before any C1 flight. The smoke runs (`c1smoke_*`, seed 92101, light) only check the
code paths and timing; they are not evaluated.

## Question

Can GNSS-aided yaw excitation during a return-to-GNSS phase increase the safe re-entry distance
L* of a multirotor in the GNSS-denied flight that follows?

Decision (user + advisor, 2026-11-04): the paper is A + C of PLAN_v3.
- **A**: the safe limit (T_safe, L*) after GNSS loss.
- **C**: a recalibration procedure that extends it.

Yaw sweeps during the outage (S0, stages R0–E3) become a control arm and a limit result: they
help only below σ_u ≈ 0.1 m/s with an accurate drag model (`E1b.md`).

Background: P2 (`P2.md`).
- The plain GNSS hover (S1) gives nothing over no recalibration.
- The sweep hover (S2) halves the b_a error at the entry, yet shortens L* (0.91–0.97 × S1).
- The full-state oracle O3 gives 1.7–1.9 × S1.
- Cause hypotheses: (1) the end-of-sweep heading jump just before the entry; (2) excitation of
  unmodelled scale / cross-axis errors; (3) the drag–wind channel; (4) hover vs. cruise drag.

## Stack (as P2)

- `wpn_simulate` mission mode, consolidated SK8 + Pixhawk 4 ('WORST'), path North at 5 m/s,
  W ∈ {20, 50} m, horizon 300 s.
- Mission: at the first loss, turn back to the edge – W/2 – ramp; hover T_cal = 40 s with GNSS;
  re-enter.
- Metric: **L*_cross** of the re-entry, the true depth past the edge at the first 1 Hz violation.
  L*_return is not computed in C1.
- Wind classes as P2:
  - **light**: MoTUS 20 Hz measured wind, calibration/dev days;
  - **moderate**: Dryden driven by the WFIP2 calibration moderate records.
- Truth: CB quadratic drag with E0's ±15 % per-axis error, IMU errors drawn per seed.

## Arms (`experiments/p2/c1_jobs.m`; same seed and wind for all arms of a class)

| arm | hover (40 s, GNSS on) | estimator | role |
|---|---|---|---|
| S1 | heading held | E0-std | baseline: plain GNSS hover |
| S2 | ±180° @30°/s for the whole 40 s, heading jumps back at the entry | E0-std | P2's procedure (mechanism reference) |
| S2H | 1 whole period (24 s) ending at ψ0 exactly at the entry, no settle | E0-std | mechanism: ending on heading |
| **S2R** | 1 whole period from the hover start, then ψ0 held ≥ 10 s (16 s) | E0-std | the fixed procedure |
| S1-kd | heading held | E0-kd | drag adaptation alone |
| **S2R-kd** | as S2R | E0-kd | the full procedure |
| O1 / O2 / O3 | S1 with wind / tilt + b_a / all states set to the truth at the entry | E0-std | headroom only; **not** a method |

- E0-kd (`wpn_e0_kd.m`) releases E0-std's drag-scale consider states at GNSS-loss detection, so
  they are estimated through the return, the hover and the re-entry.
- S1 / S2R and S1-kd / S2R-kd form the 2 × 2 factorial: sweep × drag adaptation.
- T_settle = 10 s is NUMERIC. It is the minimum hold, and S2R gets 16 s with one 24 s period.

## Sets

- **dev**: seeds 92101–92140, both classes. That is 2 classes × 40 seeds × 2 flights (std, kd)
  = 160 flights.
- **confirm**: seeds 94001–94040 (calibration range), run only if the dev gate below passes, with
  the configuration frozen. Its result is the paper's number before the test stage.
- The test seeds and test wind days remain untouched.

## Statistics

- Per seed, compute the ratio of L*_cross (floor 5 m) between two arms of the same class and W.
- Test with the Wilcoxon signed-rank test on log ratios, and report the HL estimate with its 95 % CI.
- Seeds where an arm did not re-enter or regain GNSS are reported. They are dropped from that
  pair.

## Rules (dev)

- **C1-1 procedure fix**: S2R / S1, HL lower bound > 1 at both W, per class.
- **C1-2 mechanism** (reported): S2H / S2 (ending on heading) and S2R / S2H (settling), HL + p.
- **C1-3 factorial** (reported):
  - drag adaptation: S1-kd / S1 and S2R-kd / S2R;
  - sweep: S2R / S1 and S2R-kd / S1-kd;
  - interaction: Wilcoxon on log(S2R-kd / S1-kd) − log(S2R / S1), paired per seed.
- **C1-4 headline**: S2R-kd / S1, HL [CI], per class and W. This is the candidate claim.
- **C1-5 headroom** (reported): median share of O3's log gain captured, log(arm / S1) / log(O3 / S1),
  over seeds where O3 / S1 > 1.1. Arms: S2R, S1-kd, S2R-kd.
- **Entry diagnostics** (reported, medians per arm): heading estimate error, true heading off the
  course, velocity error, wind error, b_a error, k_d error. They explain the mechanism.
- **Dev gate**: the confirmation runs if the best non-oracle arm, chosen on dev among S2R, S1-kd and
  S2R-kd by the median of its two-W HL, has an HL lower bound vs S1 > 1 at both W in both classes.

## Rule (confirm)

- The arm and configuration chosen on dev are frozen.
- **CONFIRMED** if, on seeds 94001–94040, its HL vs S1 has a lower bound > 1 at both W in both
  classes.
- **PARTIAL** if this holds in one class only.
- **NOT CONFIRMED** otherwise.

A FAIL is reported with cause hypotheses only.
