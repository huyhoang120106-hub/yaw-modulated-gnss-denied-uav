# Stage E1b criteria: which factor breaks the sweep gain (2D, dev; one factor at a time)

This file is committed before any E1b flight. It follows `E1.md`: there was no scope over the
envelope, while the R0 corner gives 1.4–2.3×. E1b starts from the corner that works and changes one
factor at a time.

## Base condition (= R0 cell s 5 m/s, σ_u 0, ΔT 2; reproduced exactly by the E1 path, `E1.md`)

| setting | value |
|---|---|
| wind | mean 5 m/s, steady, uniform direction |
| ΔT | 2 °C |
| take-off calibration | on |
| truth drag | CB quadratic (share 0) |
| filter drag error | drawn per axis, u ∈ [−1, 1] (±15 %, as R0) |

The stack is as in R0 / E1: E1 path `opt.wind_spec`, S0 branch, W 20 / 50, horizon 300 s, E0-std.
Seeds are 92101–92120.

## Cases (each a single change from the base)

| case | change | question |
|---|---|---|
| base | — | reference (expected ≈ R0: 1.46 / 2.07) |
| sig05 | σ_u 0.05, Dryden | how little turbulence breaks it |
| sig10 | σ_u 0.10, Dryden | |
| sig20 | σ_u 0.20, Dryden | |
| vk10 | σ_u 0.10, von Kármán | P3 at low turbulence |
| caloff | no take-off calibration | uncalibrated heading-dependent IMU errors |
| sh05 | truth linear share 0.5 at 10 m/s | wrong drag-law shape |
| sh08 | share 0.8 (the B2a PX4 finding) | |
| up30 | filter D2 = truth × 1.3 on both axes | drag magnitude error |
| um30 | filter D2 = truth × 0.7 on both axes | |
| ramp | crosswind ramp of +1 m/s from 30 s after t_loss over 60 s | slowly varying mean |
| gust | crosswind 1 − cos gust, 2 m/s peak, 75 m, at 30 s after t_loss | discrete gust |

Policies: fixed and sA (as R0). There are 12 cases × 2 policies × 20 seeds = 480 flights. The base flights of seeds 92101–92108 are the `e1_diag` flights, copied: their configuration is identical. That leaves 464 new flights.
`experiments/p2/e1b_jobs.m` holds the cases.

## Rules

- r = L*_sA / L*_fixed per seed (floor 5 m). Report HL [95 % CI] and the Wilcoxon p at W 20 and 50.
- **Gain kept**: the HL lower 95 % bound is > 1 at both W. **Weak**: HL > 1 with p < 0.05 at one
  W. **Broken** otherwise.
- **Drop from base**: Wilcoxon on log r_case − log r_base, paired per seed. A drop is significant
  if p < 0.05 at either W.
- **σ_u threshold**: the largest of 0 / 0.05 / 0.10 / 0.20 at which the gain is kept. It is
  compared with the Fisher estimate of 0.25–0.30 m/s for sA at ΔT = 2 (`theory_fisher.md`). The
  Fisher estimate assumes a correct drag model; a lower threshold means the filter falls short of
  the information bound.
- **Scope statement**: the cases whose gain is kept give the conditions under which the paper may
  claim the sweep helps. Every broken case is a requirement: steady wind, a known drag law, or a
  calibrated IMU. The worst broken case is the target for E3.
