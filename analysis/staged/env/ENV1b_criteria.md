# ENV1b criteria: the VDM-style baseline and three variants of the drag-scale release (dev)

Committed before any ENV1b flight. Runs on MATLAB R2022b (official platform) with `env_matlab_run('env1b')`, then `env_matlab_run('summary1b')`.

## Why (after ENV1 and the literature check)

1. **A missing published baseline.** The literature check (`LIT_competitors.md`) found vehicle-dynamic-model navigation that estimates the drag parameters and the wind **over the whole flight, including GNSS outages**: Khaghani & Skaloud; Crocoll & Trommer; Mueller et al. Our E0-kd differs in *when* the drag scale is estimated. It is held while GNSS is available and released at the loss. That difference must be tested against a baseline of this family.
2. **ENV1's weakness.** kd extends D_25 and D_50 over A1 in all 47 cells. But at long range (deviation ≫ 50 m) it drifts faster than A1 in turbulent and measured wind. Hypothesis: the released drag scale keeps drifting. Three variants that limit this drift are tested, and the drag scale is now logged so the hypothesis can be checked directly.

The variants' parameters are fixed here from earlier stages and from theory, not searched. ENV1's dev results were seen before this design; this is disclosed. The selected variant is confirmed only on held-out seeds (ENV2).

## Members (all on the same flight; E0 = A1 is row 1)

| member | drag scale k_d | role |
|---|---|---|
| E0 | held (consider) all flight | A1, PX4 EKF2-style |
| **kdall** | estimated **over the whole flight** (GNSS phase and outage); wind estimated as in E0 | **A4: VDM-style in-flight parameter estimation** (published family) |
| kd | held while GNSS; released at detection | ours (ENV1) |
| kdwin | as kd, then held again **60 s** after detection | candidate: keep the early gain, stop the later drift |
| kdbnd | as kd, projected onto **[1.0, 1.5]** after every update | candidate. Lower bound 1.0 = nominal, because an under-estimated drag is harmful (E1b). Upper bound 1.5 = C2's conservative drag. |
| kdnis | as kd, but updated only while the EMA (10 s) of the accelerometer NIS exceeds **2 × its value at detection** (revision 1) | candidate: adapt only when the drag model is seen to be inconsistent |
| cons15 | D2 × 1.5 fixed | Abl-1 |

Code: `wpn_simulate` (`env_member`, `env_post`, the bank loop), `estimator/env_ekf_step_nis.m` (unit test `tests/test_env_nis.m`: equal to E0's step, plus the NIS).
Parameters: `experiments/p2/env1b_cells.m` (`kdvar`).

## Cells (21; heading held; dev seeds 92101–92150, N = 50; e_stop 1000 m; 600 s)

- light (MoTUS), moderate and strong (WFIP2) wind × 2 / 5 / 8 / 10 m/s (12 cells);
- the 7 model-error cells at light, 5 m/s (dp15, dm15, dp30, dm30, sh08, nocal, dT5);
- calm and steady 5 m/s at 10 m/s (2 cells, where a fixed bias failed in ENV1).

Infeasible flights (airspeed > 14.7 m/s) are counted and skipped, as in ENV1.

## Metrics

- **D_ε** for ε = 25, 50 and **100 m**.
- **e_end:** the deviation at the end of the branch, 600 s. A member stopped beyond 1000 m counts as 1000 m.
- Per cell, the paired HL ratio against E0 with 95 % CI (Wilcoxon on log ratios).
- **Drag-scale log** (mean of x and y) at 60, 300 and 600 s, and kdnis's release share. These test the drift hypothesis.

## Selection rule (pre-registered)

The candidates are kd, kdwin, kdbnd and kdnis.

1. **Admissible:** in none of the 21 cells is the candidate significantly worse than E0, i.e. no CI upper bound < 1 at D_25 or D_50.
2. Among the admissible candidates, keep those whose **primary score** is within 5 % of the best. The primary score is the median over cells of HL D_50 / E0.
3. From those, choose the one with the **lowest long-range score**, the median over cells of HL e_end / E0.
4. If no candidate is admissible, kd stays.

The chosen variant is frozen for ENV2.

## Reported, not used for the choice

- **Timing:** kd / kdall at D_25, D_50, D_100 and e_end, per cell. This answers whether releasing only at the loss beats estimating throughout. It is claimed only after ENV2.
- cons15 against E0 and against the chosen variant.
- The drag-scale trajectories, which confirm or refute the drift hypothesis.

## Gate

- Pipeline complete: every flight present or counted as infeasible.
- The rule above applied by `env1b_summary`, which prints `SELECTED`.
- A FAIL is reported with cause hypotheses only.

## Revision 1 (before any ENV1b flight; Octave smoke, seed 92101 light, 120 s)

The smoke regression is exact. E0, std, hold, kd and cons15 equal ENV0a to 0 m. kdwin equals kd up to 60 s. kdbnd stays in [1.000, 1.500].

With the absolute threshold of 4, **kdnis never released**: release share 0.00, so it was E0. The filter's accelerometer NIS stays below the theoretical consistent mean, because R_am includes the model-error term. The threshold is therefore made **self-referenced**:
- kdnis is flown from the start, with the same step as E0, drag scale held. Its step equals E0's exactly (`tests/test_env_nis.m`).
- Its NIS EMA at detection is the reference.
- The drag scale is released while the EMA exceeds `nis_ratio = 2` × that reference.

The NIS EMA relative to the reference is logged (`o.env.nis`). The other members and the rule are unchanged.
