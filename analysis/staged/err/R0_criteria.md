# Stage R0 criteria: is there an ERR signal in steady light wind with bias drift? (2D, dev)

Committed before any R0 code or run. Stack: the 2D mission simulator (`wpn_simulate`, S0 branch,
straight North at 5 m/s, W ∈ {20, 50} m, horizon 300 s), E0-std in the loop (frozen 87b4e69,
including its take-off calibration sweeps), consolidated SK8 + Pixhawk 4 platform, truth drag CB
quadratic with E0's ±15 % mismatch (the A/B convention).

## Conditions

- **Wind**: deterministic steady mean, speed s ∈ {2, 5} m/s, direction uniform per seed (unknown
  to the filter), Dryden σ_u ∈ {0, 0.5} m/s (0 = no turbulence). E0's gust model uses
  max(σ_u, 0.1 m/s) (NUMERIC floor: a filter never assumes exactly no gusts).
- **Bias drift after the loss**: accelerometer thermal ramp from t_loss over 120 s with
  ΔT ∈ {2, 5} °C in the truth (ICM tempco); E0 keeps its nominal tuning (2 °C): ΔT = 5 is a model
  mismatch.
- **t_loss** uniform 120–600 s, not known in advance (no sweep before the loss).

## Policies (same seeds)

- **fixed**: heading held (E0-std as before);
- **sweep**: from detection (t_det, first missing GNSS epoch) alternating yaw ±180° at 30°/s for
  the rest of the branch (the `PLAN.md` design, continuous, no retrodiction).

Seeds 92101–92120 per cell; 8 cells × 2 policies = 320 runs.

## Rule

r = L*_sweep / L*_fixed per seed (floor 5 m); Wilcoxon signed-rank on log r, HL + 95 % CI.
- **GO** if, pooled over the σ_u = 0 cells (80 pairs), median r ≥ 1.5 and p < 0.05 at both W
  (Gate 4 of `PLAN.md`: ERR ≥ 1.5× better);
- **weak** if median r ≥ 1.10 and p < 0.05 at both W but < 1.5: continue to E1 with the sweep
  design as a factor;
- **NO-GO** otherwise: diagnose (why the sweep does not help: bias already calibrated before the
  loss, drift too small, sweep cost) before E1.
Reported per cell: medians, r, by ΔT and s; the σ_u = 0.5 cells show the turbulence effect.
