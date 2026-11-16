# G4b criteria: calibration of E1h's prediction per group of its own measured vibration

Fixed before the evaluation is run. It follows G4 (FAIL) by the user's choice (a), 2026-11-17: "theo đề xuất đi". The covariance model of E1h is **not** changed (user: "thôi ko phải làm tận gốc vấn đề"). The gate is G4's (`E1_gates.md`), unchanged.

## Method (`g4b_eval.m`; no new flight)

- Same data as G4: fit on V3's E1h flights (block C); validation on OHR's E1h flights (block D).
- Same prediction as G4: L̂_W from the filter's own 95 % position radius, √(κ · c95 · λ_max(P_pos)).
- **New: κ per group of the vehicle's own measured vibration and per W.**
  - The group key is s_meas = √(mean over the axes of E1h's noise estimate at the loss), `env.dn0`. This is the statistic the vehicle computes in flight; no truth is used.
  - The groups are s_meas < 0.6 ≤ s_meas < 1.3 ≤ s_meas m/s², the bounds of the V1 vibration groups.
  - This is group-conditional ("Mondrian") conformal calibration: Vovk, Gammerman & Shafer, *Algorithmic Learning in a Random World*, Springer 2005. It makes the guarantee hold within each group, not only pooled.
- **Fit.** κ̂_{g,W} is the smallest κ on 0.01–1000 with the fit set's miss rate in group g ≤ 5 %.

## Decision (fixed now)

- **PASS** if on the validation set, at κ̂, at both W:
  - the pooled miss rate is ≤ 5 %;
  - the median L̂/L* is ≥ 0.7.
- Otherwise **FAIL**: hypotheses only.
- **Also printed:**
  - the group sizes;
  - κ̂ per group and W;
  - the validation miss rate and median ratio per group and per cell.

## Pilot

On the 9 pilot flights the script runs; the groups match the replayed vehicles. The group sizes are too small for a reading.
