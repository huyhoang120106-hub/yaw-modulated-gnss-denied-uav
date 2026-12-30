# Stage E1b result: what breaks the sweep gain (2D, dev, one factor at a time)

Criteria: `E1b_criteria.md` (4960906, committed before the flights). There were 480 flights (464 new + 16
copied from `e1_diag`) on seeds 92101–92120. The container restarted twice; every saved file was
checked and loads, and the jobs resumed. Check: `checks/check_e1b.m`, summary in `results/e1b_summary.mat`.

## Numbers (r = L*_sA / L*_fixed per seed, floor 5 m; HL [95 % CI], Wilcoxon p; drop = paired p vs base)

| case | W 20: fixed L*, HL r [CI] p | W 50: fixed L*, HL r [CI] p | drop p (W20, W50) | verdict |
|---|---|---|---|---|
| base (R0 corner) | 159 m, 1.58 [1.11, 2.16] 0.011 | 435 m, 1.75 [1.24, 2.55] 0.003 | – | **KEPT** |
| σ_u 0.05 Dryden | 155 m, 1.34 [1.05, 1.70] 0.033 | 466 m, 1.34 [1.02, 1.79] 0.022 | 0.12, 0.033 | **KEPT** |
| σ_u 0.10 Dryden | 138 m, 1.27 [1.06, 1.61] 0.012 | 428 m, 1.29 [1.01, 1.62] 0.040 | 0.12, 0.040 | **KEPT** |
| σ_u 0.20 Dryden | 86 m, 1.00 [0.83, 1.14] 1.0 | 182 m, 1.05 [0.93, 1.23] 0.41 | 0.002, 0.006 | BROKEN |
| σ_u 0.10 von Kármán | 89 m, 1.12 [0.95, 1.27] 0.13 | 294 m, 1.09 [0.97, 1.22] 0.17 | 0.024, 0.006 | BROKEN |
| no take-off cal | 101 m, 1.34 [0.94, 1.94] 0.11 | 324 m, 1.37 [0.92, 1.83] 0.12 | 0.14, 0.044 | BROKEN (marginal) |
| drag law share 0.5 | 110 m, 0.94 [0.77, 1.24] 0.73 | 223 m, 1.30 [1.08, 1.62] 0.005 | 0.017, 0.25 | weak |
| share 0.8 (PX4, B2a) | 61 m, 0.94 [0.81, 1.09] 0.43 | 130 m, 1.38 [1.17, 1.69] 0.002 | 0.007, 0.25 | weak |
| filter drag × 1.3 | 137 m, 1.01 [0.92, 1.12] 0.81 | 281 m, 1.33 [1.13, 1.95] 8e-5 | 0.019, 0.33 | weak |
| filter drag × 0.7 | 46 m, **0.93 [0.88, 0.99] 0.007** | 122 m, **0.93 [0.84, 0.99] 0.019** | 0.0009, 0.0005 | **BROKEN (harm)** |
| crosswind ramp 1 m/s / 60 s | 165 m, 1.44 [1.11, 1.82] 0.004 | 361 m, 1.11 [1.00, 1.36] 0.048 | 0.25, 0.011 | **KEPT** |
| crosswind 1 − cos gust 2 m/s | 154 m, 1.32 [1.05, 1.57] 0.007 | 204 m, 1.18 [0.75, 1.89] 0.35 | 0.19, 0.22 | weak |

**σ_u threshold** (Dryden) is **0.10 m/s**. The Fisher estimate for sA at ΔT = 2 is 0.25–0.30 m/s
(`theory_fisher.md`). The filter therefore reaches about a third of the information bound under
turbulence.

## Scope statement (dev; to be confirmed on held-out seeds before the paper uses it)

With E0-std, the PLAN.md sweep (sA) improves the safe GNSS-denied depth by 1.3–1.8× when all of the
following hold:

1. the turbulence is weak: σ_u ≲ 0.1 m/s with Dryden, and less than 0.1 with von Kármán;
2. the drag magnitude is not under-estimated. It may be over-estimated: × 1.3 still keeps the W 50
   gain. Under-estimation by 30 % makes the sweep harmful;
3. the drag law is close to the filter's (quadratic). With a mostly linear law (PX4 share 0.8) only
   the wide corridor (W 50) gains;
4. the IMU is calibrated at take-off. Without it the gain is 1.34–1.37× but no longer significant at
   n = 20;
5. the mean wind is steady or slowly varying. A 1 m/s ramp keeps the gain; a 2 m/s discrete gust
   keeps it only at W 20.

The advisor's scope — light, non-random wind — is therefore necessary but not sufficient. The
binding conditions are **turbulence intensity** and **drag-model accuracy**, not the mean wind
speed. Real light wind near the ground has σ_u ≈ 0.5 m/s (MoTUS calibration days, about 1–2 m/s
mean), far above 0.1. As it stands, ERR with E0-std would not help in the measured light winds. This
is the negative result the paper must state.

## Reading

- **Under-estimated drag (× 0.7) is the worst case. It is the only one where the sweep causes
  significant harm.**
  - E0-std holds the drag scale k_d (states 22:23) as consider states: it never learns it.
  - With too little drag, the filter attributes the missing drag to wind and bias. The sweep
    modulates this error at the sweep frequency, where the bias signal lives.
  - With too much drag (× 1.3), the error largely cancels in the bias estimate and W 50 still gains.
  - The asymmetry fits the B2a finding: real PX4 vehicles have more drag at low speed than a CB
    quadratic predicts (linear share 0.75–0.80).
- **Turbulence is the second limit.** The threshold, 0.1 m/s, is about 3× below the information
  bound.
  - One cause is E0-std's gust model: σ is the truth σ floored at 0.1, and τ = L / wind speed rather
    than L / airspeed (the E0-std convention).
  - Another is the drag-model coupling above.
- **These two are the E3 targets** (`E3_criteria.md`): (a) estimate k_d during the sweep; (b) only if
  (a) leaves a gap, revisit the gust model.
