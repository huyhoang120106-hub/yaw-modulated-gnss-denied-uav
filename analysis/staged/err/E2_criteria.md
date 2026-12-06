# Stage E2 criteria: ablations inside the operating envelope (2D, dev)

Written and committed before any E1 result was read, while E1 dev was running. E2 runs after
E1-c. Its conditions come from the E1 dev scope box (`results/e1_scope_dev.mat`). If E1 finds no
scope, they come from the full E1 ranges.

## What E2 answers

1. **Which sweep.** Does the Fisher optimum sC (±180° @45°/s, `theory_fisher.md`) beat sA and sB
   (prediction P5)?
2. **How long.** Is a finite burst enough, or must the sweep run continuously? What does starting
   late cost?
3. **Why it works.** R0 showed that the gain does not come from the post-loss drift, so the likely
   source is bias–wind confusion at the loss. E2 tests that with oracles: E0's bias + tilt set to
   the truth at t_loss (FOb), or E0's wind set to the truth (FOw), with P unchanged. It also
   measures how much of the oracle gain the sweep recovers, and what the sweep adds beyond it.

## Arms (`experiments/p2/e2_arms.m`; same seed, same wind, per condition)

| arm | heading after detection |
|---|---|
| F | held |
| sA | ±180° @30°/s (PLAN.md) |
| sB | ±90° @45°/s |
| sC | ±180° @45°/s (Fisher optimum on the grid; 45°/s = PX4 MPC_YAWRAUTO_MAX) |
| sCb | sC for 4 periods (64 s), then held (it ends at ψ0) |
| sCd | sC starting 2 periods (32 s) after detection |
| FOb | held, bias + tilt oracle at t_loss |
| FOw | held, wind oracle at t_loss |
| sCOb | sC, bias + tilt oracle at t_loss |

## Set

- 60 conditions, seeds 92101–92160 (dev), drawn by `e1_design` with design stream 3, all inside the
  E1 dev scope box.
- 9 arms per condition, 540 flights.
- The stack is as in E1 (S0 branch, W 20 / 50, horizon 300 s, E0-std, SK8 + Pixhawk 4).

## Rules

For each pair: per-condition ratio of L* (floor 5 m), Wilcoxon signed-rank on the log ratio, and
HL + 95 % CI, at both W. Checked by `checks/check_e2.m`.

- **E2-1 (P5)**: sC / sA HL > 1 with p < 0.05 at both W, and sC / sB likewise. Each is reported as
  PASS / FAIL.
- **E2-2 (burst)**: sCb / sC is non-inferior if the lower 95 % bound of the HL is ≥ 0.90 at both W.
  - PASS: a 64 s burst is enough, which is the event-triggered design.
  - FAIL: the sweep must continue.
- **E2-3 (delay)**: sCd / sC HL and p are reported. The prediction is < 1: the information gathered
  in the first 32 s matters.
- **E2-4 (mechanism)**: FOb / F and FOw / F HL are reported (where the error at the loss lies). On
  conditions where FOb / F > 1.1, the share of the oracle's log gain that sC recovers is the median
  of log(sC / F) / log(FOb / F).
  - Prediction from R0: FOb / F is large and sC recovers a substantial part of it.
- **E2-5**: sCOb / FOb HL and p are reported. This is the value of the sweep beyond knowing the bias
  at the loss (drift tracking, heading-dependent errors).

The pipeline is checked on planted effects (`tests/test_e2_pipeline.m`) before any E2 flight.

## Not in E2 (reasons)

- **Retrodiction (the R of ERR).** In a linear-Gaussian model the RTS smoother leaves the current
  estimate unchanged (x̂_s(n) = x̂_f(n)). Retrodiction can only help through relinearisation
  (iterated smoothing) or through model error. E3 builds an iterated smoother only if E2 shows a
  large gap between sCOb and sC that a better bias estimate would close.
- **Drag model and learned residual.** The drag factors are already in E1 (PRCC). A learned
  residual is built in E3 only if E1 / E2 show drag error to be the bottleneck.
