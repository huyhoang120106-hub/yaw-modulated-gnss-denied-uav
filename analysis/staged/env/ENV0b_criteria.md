# ENV0b criteria: hybrid physics + learned drag residual inside E0-kd ("ours + NN")

Committed before the training flights and the checks. The plan is `analysis/PLAN_ENV.md`, Section 4.
ENV0a (the bank, baselines, yaw) is checked separately.

## Design (fixes the three WP-N failure causes)

| item | decision |
|---|---|
| Model | E0-kd with drag specific force f_d(v_r)/m + r(v_r). r is a small MLP. The residual enters the velocity prediction and the accelerometer model alike (the drag term appears in both), with its Jacobian. File: `estimator/env_ekf_step_nn.m`. |
| Input | E0's body-frame air velocity v_r = R̂ᵀ(v̂ − ŵ) (2). No estimated tilt, no window. Thrust is **not** an input: the 2D truth drag has no thrust term, so it could only fit noise (deviation from the PLAN_ENV wording, stated here). |
| Inputs clipped | to the training range box (no extrapolation; the clipped Jacobian column is 0). |
| Label | **Still-air label from calm-air calibration flights.** GNSS phase only (t < t_loss, t ≥ 60 s): acc − b̂_a − f_d(v_g)/m, where v_g = R̂ᵀv̂ is the GNSS-aided ground velocity in the body frame (air velocity in still air), and E0's physical drag model has the drag-scale states applied. The network input is the same v_g. At deployment the input is E0's air velocity v̂_r. No learned wind is fused as a measurement. The network's output never feeds its own labels. |
| Network | 2 → 16 → 16 → 2 tanh, 354 parameters. WP-N trainer (`wpn_nn_train`: Adam, early stopping on validation). |
| Training data | Dev seeds 92151–92200, disjoint from ENV1's 92101–92150, ENV2's calibration seeds and the test seeds. Per truth law: CB quadratic ('base') and linear share 0.8 ('sh08'). One network per law: the vehicle learns from its own logs. Calm air (drag-calibration flights, as on a calm day). Speeds 2 / 5 / 8 / 10 m/s, cycled over the seeds. Training seeds 92151–92190, validation 92191–92200. |
| Deployment | Bank member 'kdnn': the hybrid model over the whole flight, drag scale released at detection as E0-kd. 'sh08' conditions use the sh08 network; all other conditions use the base network. |
| Expectation | PLAN_ENV: the network can matter only where the drag-law **shape** is wrong (sh08). Per-flight drag-scale draws (±15 %) are random across flights and not learnable. |

## Why calm-air calibration flights (pre-check smoke, training seeds 92151 / 92152, sh08, 5 m/s)

- **The filter's own label carries no information.**
  - The label acc − b̂_a − f_d(v̂_r)/m at E0's estimated air velocity is about 0: mean −0.008 against a true residual of −0.82 m/s², in calm air.
  - Its correlation with the true residual was 0.03 in light wind.
  - With GNSS, E0 absorbs the drag-law error into its wind estimate: a false wind of about 1.4 m/s in calm air (v̂_r 6.3 m/s against the true 5.0).
  - This is the WP-N mechanism again: labels built from the filter's own wind are circular.
- **The still-air label works only in still air.**
  - In calm air it gives −0.76 against the true −0.82 m/s² (the rest is the b_a error).
  - In light wind it is biased by the unknown wind (−1.30 against −0.61).
- Training is therefore on calm-air flights, which is the physical analogue of drag calibration on a calm day.
- The filter label's R² is reported next to the still-air label's.

## Checks

| # | check | pass threshold (CHECK) |
|---|---|---|
| N1 | Unit tests: NN Jacobian against central differences; clipping; a zero network equals E0's step (`tests/test_env_nn.m`) | PASS |
| N2 | Planted residual recovered (sh08 law). On the validation samples: the network at the **true** air velocity against the true residual (truth used for evaluation only). | R² ≥ 0.5 |
| N3 | No harm where there is nothing to learn: base, light, 5 m/s, Y0, seeds 92101–92110 | median e_kdnn / e_kd (120 s) ∈ [0.8, 1.25] |
| N4 | Report only (decided in ENV1, not here): sh08, light, 5 m/s, Y0, seeds 92101–92110 | median e_kdnn / e_kd at 120 s and 300 s |

Also reported:
- R² of the labels themselves against the true residual (label noise), for the still-air label and for the filter label;
- the base network's R², expected to be about 0;
- training sizes and the best epoch.

If N2 fails, the cause is diagnosed (label noise vs network). Nothing is tuned against N3 or N4.
