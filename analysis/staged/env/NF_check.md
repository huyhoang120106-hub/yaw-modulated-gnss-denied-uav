# NF check: does the drag / wind calibration model fit real flights? (2026-12-01; internal check only)

**Data:** Neural-Fly (aerorobotics/neural-fly @ 0ed5024; `data/training/custom_random3_baseline_{nowind,10..50wind}.csv`):
- custom PX4 quadrotor, Caltech wind tunnel, steady fan wind;
- 120 s per condition, 50 Hz, averaged to 5 Hz blocks (as the simulation's GNSS fixes);
- the body-frame aerodynamic residual force `fa` [N] against the body-frame ground velocity (motion capture).

**Licence:** "personal and educational use only; written permission from the authors is required for further use". Nothing here goes into a paper before the authors' permission.

## Verified

**1. The heading is nearly held in these flights:** the yaw range is 7–24°. As in our NM figure-eight, the vehicle's offset (bias) and a constant wind are confounded for the linear form.

**2. With no wind, the linear drag fits best at low speed** (95 % of horizontal speeds ≤ 1.9 m/s):

| form | RSS |
|---|---|
| L | 79.1 |
| Q | 107.1 |
| mixed | 78.1 |

The linear coefficients are 0.81 / 0.79 N/(m/s).

**3. The fitted linear slope grows with the fan wind:**

| fan | c_x [N/(m/s)] | c_y [N/(m/s)] |
|---|---|---|
| none | 0.81 | 0.79 |
| 6.1 m/s | 1.16 | 0.92 |

At larger airspeeds the drag is steeper than linear: a quadratic part matters, as the mixed form 'M' that YC's calibration chose in 126 of 150 flights.

**4. With the no-wind offset taken as the vehicle's known offset, a free constant wind is recovered close to the fan speed** (direction consistently −x, cross component ≤ 0.31 m/s):

| fan [m/s] | 1.3 | 2.5 | 3.7 | 4.9 | 6.1 |
|---|---|---|---|---|---|
| linear form | 1.70 | 2.46 | 3.25 | 4.44 | 5.17 |
| mixed form | 1.90 | 3.02 | 4.11 | 5.00 | 5.60 |

The fan speeds are the authors' duty-cycle conversion, not measurements at the vehicle.

## Reading

- **Supports, on real flights:** the drag model's structure (linear at low speed, a quadratic part at higher speed); the bias / wind confounding with a held heading; and that separating the offset makes the wind recoverable (here within about 10–25 % of the nominal fan speed above 2 m/s).
- **Not tested here:** the heading-change separation (YC) and the whole-series fit with gusts (the fan wind is steady, the heading nearly fixed).
- **Worth the permission request:** yes, as real-flight evidence for the drag model and for the confounding finding.

## 5. Learned force model (Neural-Fly style) vs our physics drag model (2026-12-01)

User question: "dùng neural-fly và xin được phép có cải thiện đáng kể không". Script `experiments/nf/nf_learned_vs_physics.py`
(no data in the repo). Leave one wind condition out; both models adapt on the held-out condition's first 30 s and are
scored on the remaining ~90 s; body x, y force RMSE [N]:

| condition | constant | physics (ours) | learned, no adaptation | learned + 30 s adaptation |
|---|---|---|---|---|
| nowind | 0.645 | **0.385** | 1.159 | 0.526 |
| 10wind | 0.724 | **0.433** | 0.852 | 0.570 |
| 20wind | 0.850 | **0.559** | 0.896 | 0.747 |
| 30wind | 0.910 | **0.688** | 1.059 | 0.729 |
| 40wind | 0.972 | **0.639** | 1.030 | 0.801 |
| 50wind | 1.006 | **0.622** | 1.395 | 0.861 |
| median | 0.880 | **0.591** | 1.044 | 0.738 |

- The physics model (4 coefficients + 2 offsets + a constant wind per axis pair) beats the learned model in all 6
  conditions; learned + adaptation is 1.25× its error at the median (0.738 / 0.591).
- Without adaptation the learned model is worse than a constant (1.044 vs 0.880): with 5 training winds it does not
  transfer to a new wind.
- Limits: simplified Neural-Fly (no DAIML adversarial training, sklearn MLP, not the authors' torch code); steady fan
  wind; 5 training conditions; scored on force, not on navigation. A full DAIML could narrow the gap; nothing here
  shows it would reverse it.

**Reading:** a learned force model is not expected to give a significant gain in this paper. Neural-Fly's data are
worth asking for as real-flight evidence for C2 (drag structure, the bias / wind confounding), not as a model.

## 6. Neural-Fly's own method (DAIML, the authors' code) vs our physics drag model (2026-12-01)

User: "sao ko dùng đúng chuẩn phương pháp của neural-fly". Script `experiments/nf/nf_daiml_vs_physics.py`: the
authors' `mlmodel.py` / `utils.py` imported from the clone, their notebook's hyperparameters (dim_a 3, α 0.01, lr 5e-4,
SN 2, γ 10, K 32, batch 256, crossentropy adversary, the epoch-200 model), trained on their 6 training conditions;
tested on their held-out figure-8 flights (baseline controller) with their protocol: adapt `a` by least squares on
samples 0:1000 (20 s), predict 1000:2000. Added the gusty flight 70p20sint (not in their test regex). Our physics model
fitted on the same 20 s. 5 training seeds. Body x, y force RMSE [N]:

| test flight | constant | physics (ours) | Neural-Fly DAIML, median [min, max] over 5 seeds | NF / physics |
|---|---|---|---|---|
| no wind | 0.539 | 0.425 | **0.388** [0.378, 0.406] | 0.91 |
| 35 % fan | 0.756 | **0.585** | 0.596 [0.589, 0.613] | 1.02 |
| 70 % fan | 0.961 | **0.710** | 0.713 [0.690, 0.727] | 1.01 |
| 100 % fan | 1.211 | **0.793** | 0.980 [0.922, 1.010] | 1.24 |
| 70 % ± 20 % sinusoid (gusty) | 1.644 | **0.983** | 1.610 [1.512, 1.652] | 1.64 |
| median | | 0.710 | 0.713 | |

- With the authors' own method the learned model **ties** our physics model at no / light / moderate wind (NF better by
  9 % with no wind, within 2 % at 35 and 70 %), and is **worse in strong wind (1.24×) and in gusty wind (1.64×, barely
  better than a constant)**. No seed reverses this (the min over seeds is above physics at 100 % and gusty).
- Check 5's simplified model understated Neural-Fly at low wind (there physics won everywhere); the conclusion where
  it matters for this paper (strong and gusty wind) is the same.
- Limits: force prediction, not navigation; batch adaptation on 20 s (their offline validation protocol); in flight
  Neural-Fly adapts `a` online with a Kalman filter, which could follow the gusts better, but our EKF also tracks the
  wind online, so that comparison belongs inside the filter, not here; one vehicle; fan wind.

**Reading:** Neural-Fly would not give a significant gain where our paper is hard (strong, gusty wind); at light wind
the most it buys is about 10 % on the force, where the drift is already small. Asking permission is still worth it,
for the data as real-flight evidence (checks 1–4), not for the model.
