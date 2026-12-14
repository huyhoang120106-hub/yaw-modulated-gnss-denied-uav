# Stage E1 criteria: operating envelope of the yaw sweep (2D, dev → held-out confirmation)

Committed before any E1 run. Runs start after the R0 report (`R0.md`). If R0 is NO-GO, a short
diagnosis from the R0 logs (bias at the loss, size of the drift, cost of the sweep) is written first.
The E1 design below does not change.

The advisor asked for light, non-random wind plus model-parameter uncertainty: run many cases and let
the conditions where ERR works define the paper's scope. E1 does this with a Latin hypercube over the
conditions. The scope is found on dev seeds and then confirmed on held-out seeds with a fresh design.

## Stack (as R0)

- `wpn_simulate` mission mode, S0 branch: straight North at 5 m/s, W ∈ {20, 50} m, horizon 300 s.
- L* = depth at the first 1 Hz violation.
- E0-std in the loop (frozen 87b4e69), consolidated SK8 + Pixhawk 4 ('WORST').
- t_loss is uniform over 120–600 s and unknown in advance.
- The truth wind is a synthetic series (`wind/gust_series2.m`, exact spectral synthesis). It has its
  own stream (seed + 500000), so it is shared by the three policies of a condition.
- E0 keeps its nominal models:
  - gust model σ = max(σ_u, 0.1), τ = L_MIL / speed;
  - quadratic CB drag with the D2 error below;
  - thermal tuning for 2 °C.

## Factors (Latin hypercube, 13 columns, `experiments/p2/e1_ranges.m`; all RANGE)

| factor | range | why |
|---|---|---|
| mean wind speed | 0.5–6 m/s, direction uniform | light wind: Beaufort 1–3, up to the 3/4 boundary |
| σ_u | 0–0.7 m/s | up to MIL-F-8785C light-turbulence σ_u at 20 m for W20 ≈ 4 m/s; the MIL line σ_u ≈ 0.18·W20 is drawn on the maps |
| turbulence model | Dryden / von Kármán (½ each) | both kept (user); P3 |
| deterministic form | steady / ramp / 1 − cos gust (⅓ each) | non-random wind (advisor) |
| ramp | Δ 0.5–2 m/s, direction uniform relative to the mean, start 0–120 s after t_loss, duration 30–180 s | slowly varying mean |
| gust | peak 1–3 m/s, total length 25–150 m, start 0–150 s after t_loss, direction uniform | MIL-F-8785C discrete gust shape |
| ΔT after the loss | 0–5 °C | accelerometer drift after the loss (user): without drift ERR has nothing to correct |
| drag magnitude error | filter D2 = truth × (1 + 0.15u), u ∈ [−2, 2] (±30 %) | parameter uncertainty; this also covers mass, since only D/m enters the 2D aiding |
| drag law | truth linear share 0–0.9 at V_ref = 10 m/s | CB quadratic (0) up to the PX4 finding of B2a (0.75–0.80) |
| turbulence length | truth L = L_MIL × [0.5, 2] (log-uniform) | wind-model uncertainty |
| take-off calibration | on / off (½ each) | with or without E0-std's take-off cal sweeps (well vs poorly calibrated bias at the loss) |

## Policies (same seed, same wind, per condition)

- **fixed**: heading held.
- **sA**: alternating ±180° at 30°/s from detection (the `PLAN.md` design, as R0).
- **sB**: alternating ±90° at 45°/s from detection. This is the theory's faster, smaller sweep
  (`theory_spectral.md`); 45°/s is the PX4 default MPC_YAWRAUTO_MAX.

Continuous sweeps only, with no retrodiction (retrodiction is tested in E2).

## Sets

- **dev**: seeds 92101–92200, one condition per seed, design stream 1. That is 100 × 3 = 300 flights.
- **held-out confirmation**: seeds 94001–94100 (calibration range, before any test), design stream 2.
  - The LHS is redrawn until 60 conditions fall inside the dev scope box and 40 outside.
  - 300 flights.
- The test seeds and test wind days are not touched (E5).

## Response

r_P = max(L*_P, 5) / max(L*_fixed, 5) per condition and W, for P ∈ {sA, sB}. Wilcoxon signed-rank on
log r, with HL + 95 % CI. Infeasible flights (airspeed > 14.7 m/s) are excluded; none are expected
(airspeed ≤ 11 m/s).

## Rules

**E1-a envelope (dev, descriptive).**
- PRCC (partial rank correlation) of log r_P with each factor, at each W.
  - Continuous factors: speed, σ_u, ΔT, |u|, share, L scale.
  - Binary factors: model, cal, ramp, gust.
- p from the t statistic with n − 2 − (k − 1) degrees of freedom.
- Maps of r over (speed, σ_u) and (ΔT, σ_u).

**E1-b scope (dev).**
- For each sweep policy, search every box of one or two clauses. Clauses are:
  - continuous: speed ≤ / ≥ c, σ_u ≤ c, ΔT ≥ c, |u| ≤ c, share ≤ / ≥ c, L scale ≤ / ≥ c, with c at
    the dev deciles 10–90 %;
  - categorical: model =, cal =, form =.
- A box is valid if it holds n ≥ 25 dev conditions and, at both W, the **lower 95 % bound of the
  HL estimate of r** is ≥ 1.5. This implies p < 0.05.
  - Why this rule and not a median ≥ 1.5 rule: the pipeline test (`tests/test_e1_pipeline.m`, a
    planted 2× gain at σ_u ≤ 0.35) showed that a median rule picks a box too wide, with half its
    points at no gain (speed ≥ 1.03, median 1.53).
  - The lower-bound rule finds σ_u ≤ 0.42 on that test.
  - The rule was fixed before any E1 flight.
- The scope is the valid box with the most conditions. Ties go to the higher min-over-W lower bound.
- The scope policy is the sweep policy whose scope is larger.
- If no box is valid at 1.5, repeat at 1.2. That gives a **weak scope**.
- If none is valid at 1.2 either: **no scope** is the negative result, reported as such.

**E1-c confirmation (held-out).** For the scope policy, using the 60 inside-box conditions:
- **CONFIRMED** if the HL estimate of r is ≥ the threshold the box was found at (1.5 or 1.2) and
  p < 0.05, at both W;
- **CONFIRMED WEAKER** if HL ≥ 1.1 and p < 0.05 at both W;
- **NOT CONFIRMED** otherwise.

The 40 outside-box conditions are reported descriptively (HL, p). The prediction is that r is lower
there.

**E1-d theory predictions** (dev; each PASS / FAIL with its numbers, for the scope policy, or sA if
there is no scope):
- **P1**: PRCC(σ_u) < 0 and PRCC(ΔT) > 0, each with p < 0.05 at both W.
- **P2**: on dev conditions with σ_u ≥ 0.3, the Wilcoxon on log(L*_sB / L*_sA) has median > 0 and
  p < 0.05 at both W.
- **P3**: on dev conditions with σ_u ≥ 0.2, log r has a lower median under von Kármán than under
  Dryden, with Mann–Whitney p < 0.05 at both W.
- **P4** (amplitude optimum) is deferred to E3.

**Harm (reported).** The share of dev conditions with r < 0.8 per policy and W: the cost of sweeping
where it does not help.

The box search on dev is optimistic by construction. The held-out confirmation is the reported number
for the scope. A FAIL is reported with a cause hypothesis only (CLAUDE.md).
