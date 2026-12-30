# Stage 3: E0-std over the 120 s outage (diagnostic, no pass rule)

| | |
|---|---|
| E0 | E0-std, frozen at 87b4e69 (`experiments/wpn/wpn_e0_std.m`), not modified. The estimator, E0-std and parameter files are unchanged since the freeze |
| `wpn_simulate` additions | the truth-ablation branches (the baseline branch is bit-identical, test) |
| runner | `experiments/wpn/stage3_run.m` |
| check script | `checks/check_stage3.m`, committed before the flights (c84940b) |
| results | `results/stage3*.mat` (not in git) |
| platform | Octave 8.4 |

**Setup:**
- 100 flights: 50 development seeds 92101–92150, × 2 winds. No v2 test seed was used.
- **Dryden first** (the WP-N test wind: 7 m/s toward 30°, σ_u 1.5 m/s, 20 m), **then
  MoTUS** (the three v1 days).
- t_loss as in stage 2 (the same draws); GNSS off for 120 s after t_loss.
- G1 drift WORST, heading 1°, estimator D2 drawn per seed, method N2.
- No branch diverged.
- **The MoTUS flights reproduce stage 2 exactly:** the t_loss tilt and accelerometer-bias
  Mahalanobis differ by 0.

**Correction after the flights:** the T3.6 day split used a day-name slice one character
short and stopped with an error. Only that slice was fixed (bef49f1); the evaluation was
rerun on the same data.

τ = time after t_loss; e = p − p̂; r95 = √(5.991 λ_max(P_k)).

## T3.1 / T3.2: position NEES (2 dof)

Mean over the seeds, against the two-sided 95 % band of the mean.

| τ [s] | 0 | 15 | 30 | 60 | 90 | 120 |
|---|---|---|---|---|---|---|
| band (N = 50) | 1.48–2.59 | | | | | |
| **Dryden** mean NEES | 2.15 | 2.15 | 3.00 | 4.94 | 6.95 | **10.21** |
| **MoTUS** mean NEES | 2.19 | 2.78 | 4.57 | 5.87 | 6.90 | **9.05** |

| | share of τ inside the band | **T3.2: first τ above the band** | first τ below |
|---|---|---|---|
| Dryden | 16 % | **19 s** | never (to 120 s) |
| MoTUS | 10 % | **12 s** | never |

At t_loss the position covariance is consistent. It then grows too slowly: by 120 s the
mean NEES is about 9–10, roughly 2.2× the error std the covariance claims. The estimate
never becomes conservative.

## T3.3: |e| / r95(P_k), median (90th percentile)

| τ | 15 s | 30 s | 60 s | 120 s |
|---|---|---|---|---|
| Dryden | 0.50 (0.89) | 0.61 (1.07) | 0.80 (1.29) | 1.08 (1.99) |
| MoTUS | 0.54 (1.05) | 0.75 (1.53) | 0.69 (1.53) | 0.81 (2.06) |

- The disc radius (λ_max-based) covers the median seed until about 120 s (Dryden) or
  beyond (MoTUS).
- The 90th percentile leaves it from 15–30 s on and reaches about 2× at 120 s. The tail
  seeds drive the inconsistency.

## T3.4: error share removed by the truth ablations at t_loss

Each ablation sets E0's estimate of the named states to the truth at t_loss (P
unchanged):
- **(a) wind:** mean state = the true low-pass wind (Dryden mean / measured 10 s mean),
  gust = the rest;
- **(b) tilt + accelerometer bias:** the effective bias;
- **(c) velocity.**

Share = 1 − median_s|e_abl| / median_s|e_base|; the RMS-based share is in brackets.

| | 30 s | 60 s | 120 s |
|---|---|---|---|
| **Dryden** baseline median \|e\| | 27.3 m | 77.9 m | 223.6 m |
| (a) wind | 12 % (12 %) | 17 % (18 %) | 23 % (19 %) |
| (b) tilt + b_a | **29 % (23 %)** | 18 % (21 %) | **32 % (28 %)** |
| (c) velocity | −1 % (2 %) | −4 % (4 %) | −8 % (−4 %) |
| **MoTUS** baseline median \|e\| | 33.9 m | 72.7 m | 168.3 m |
| (a) wind | **50 % (44 %)** | **40 % (44 %)** | 15 % (**−20 %**) |
| (b) tilt + b_a | 35 % (13 %) | 19 % (6 %) | 9 % (12 %) |
| (c) velocity | 22 % (7 %) | 1 % (3 %) | 2 % (3 %) |

- **Dryden (stationary wind model):** the tilt / accelerometer-bias error is the largest
  single source at every horizon (18–32 %). Wind follows at 12–23 %. Velocity is
  negligible.
- **MoTUS:** the wind at t_loss dominates the first minute (40–50 %).
  - By 120 s its share falls to 15 %. The RMS share is −20 %: on the tail seeds a perfect
    wind *at t_loss* ends further away. The measured wind changes after the loss, and a
    perfect initial wind held by the model is not better.
  - Tilt + b_a gives 9–35 %. Velocity matters only at 30 s (22 %).
- **The shares do not add up** (nonlinear, correlated sources).

## T3.5: the observable combination at t_loss

The combination is c = g δθ − R(ψ̂) δb_a, with δ = truth − estimate (= g dθ + R db_a with
db_a = estimate − truth). Its covariance is J P Jᵀ.

| Mahalanobis (2 dof) | median | 90th pct | max | share within the 95 % radius (2.45) |
|---|---|---|---|---|
| **Dryden:** combination g δθ − R δb_a | **1.14** | 1.96 | 2.98 | **96 %** |
| Dryden: tilt alone | 4.46 | 6.25 | 7.15 | 6 % |
| Dryden: accelerometer bias alone | 8.13 | 9.46 | 10.50 | 0 % |
| **MoTUS:** combination | **1.09** | 2.29 | 2.99 | **92 %** |
| MoTUS: tilt alone (= stage 2) | 2.04 | 6.64 | 16.87 | 52 % |
| MoTUS: accelerometer bias alone (= stage 2) | 4.35 | 20.60 | 71.21 | 36 % |

For a consistent 2-dof estimate the expected median is 1.18 and 95 % of seeds lie within
the radius.

- **The combination is consistent:** median 1.09–1.14, 92–96 % within the radius.
- **The tilt / b_a inconsistency of stages 1–2 is in the split between tilt and b_a**,
  which the GNSS phase cannot observe at a fixed heading. It is not in the combination
  that the velocity dynamics see.
- After the loss, however, the split does matter. The tilt + b_a ablation (T3.4b) removes
  9–35 % of the error, and the position NEES leaves its band from 12–19 s.

## T3.6: MoTUS by day

| | N | mean NEES at 15 / 30 / 60 / 120 s | band | inside band | first τ above | \|e\|/r95 median (90th) at 15 / 30 / 60 / 120 s |
|---|---|---|---|---|---|---|
| **2018-12-20** | 15 | 3.31 / 4.23 / 4.54 / **10.12** | 1.12–3.13 | 7 % | **9 s** | 0.57 (1.26) / 0.78 (1.27) / 0.70 (1.33) / 0.87 (**2.29**) |
| 2018-11-15 + 11-25 | 35 | 2.56 / 4.72 / 6.44 / 8.59 | 1.39–2.71 | 14 % | 17 s | 0.52 (1.05) / 0.64 (1.55) / 0.67 (1.67) / 0.68 (2.06) |

The windiest day (2018-12-20; see stage 2) leaves the band about 8 s earlier and ends
higher. The other two days are worse at 30–60 s. The difference between days is moderate
against the overall NEES growth to 9–10.

## Summary

1. **At t_loss, position and the observable tilt / b_a combination are consistent.**
2. **During the outage the position covariance grows too slowly.** The mean NEES leaves its
   band after 12 s (MoTUS) or 19 s (Dryden), and reaches 9–10 at 120 s, in both winds.
3. **The missing error growth comes from:**
   - the tilt / b_a split (unobservable at fixed heading, overconfident in E0-std);
   - with measured wind, the wind changing after the loss.
4. **The χ² disc r95 is still conservative for the median seed.** The 90th percentile
   exceeds it about 2× at 120 s. Any χ²-based escape time inherits this tail.

**Stopped after stage 3.**
