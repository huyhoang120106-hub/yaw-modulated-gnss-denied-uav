# OH criteria: headroom of E1h, measured with oracles

The stage is a diagnosis (where is gain left?), not a gate. The reading rules are fixed here, before any OH flight beyond the pilot. It belongs to the E1g optimisation (user, 2026-11-16: measure the headroom before claiming E1h is optimal).

## Oracles (truth given to E1h for the measurement only; never an estimator)

| flyer | oracle | what it removes |
|---|---|---|
| `e1h` | none | the reference |
| `e1ho_d` | **drag**: at the calibration time, the truth drag law per unit mass, at the estimator's mass, with the drag scale 1 and the floor uncertainty | the drag-calibration error (O4: an information limit of the mission data) |
| `e1ho_dw` | **drag and wind at the loss**: the drag oracle, plus at the loss the member's wind set to the best predictor of the coming wind: the static state = the truth's 10 s low-pass (LOSS_RESET 'wind_mean'), the gust state = 0; P unchanged. *Revised after the pilot, before the large run:* the first version also put the instantaneous turbulence into the gust state. That turbulence changes at once, while the gust state holds it for 5–10 s, and the pilot showed it hurting (moderate 92102: 85 against 303 m at W 20) | compared with `e1ho_d`: the wind / air-velocity error at the loss once the drag is right (O1, O2) |
| `e1ho_w` | wind at the loss alone | **not flown** (revised after the pilot, before the large run). With a miscalibrated drag the wind estimate **compensates** the drag error. In pilot seed 92103 the calibration chose form Q for a near-linear law (drag about −70 % at cruise), and E1h's wind error at the loss was 3.9 m/s while its position error stayed near 2 m. Resetting the wind alone breaks that balance, so it does not measure the wind's headroom |
| `e1ho_n` | noise: the truth per-sample accelerometer std instead of E1h's own estimate | **not flown here.** With the simulator's white vibration E1h's estimate is already exact, so it would show no headroom by construction. RV2 found real vibration coloured; this oracle returns with the realistic vibration (V1 / V2) |

Everything else is E1h's. Nothing of the truth reaches the estimator outside these oracle flyers.

## Flights (`oh_cells`, `oh_jobs`)

- G3d's 6 core cells (light, moderate × 0.15 / 0.85 / 2.2 m/s², `tdb2a`), path, branch and closed loop.
- **Seeds: dev block B, 92251–92300.** Unused (O4 was withdrawn before its run); their purpose, the OH headroom, is written here before use.
- Flyers **`e1h`, `e1ho_d`**: 2 × 6 × 50 = **600 flights** on the user's MATLAB (set `oh`).
- **The drag+wind oracle waits for its redesign** (revised after its re-pilot, before the large run). Even with the mean-only wind it hurt in a pilot flight (moderate 92102: 80 against 303 m at W 20). Hypothesis: the reset keeps P's old wind–velocity cross-covariances, so the filter pulls the wind back at once. An oracle must also set the covariance it implies.
- Meanwhile E1h's wind error at the loss (`ewl`, truth for logging only) is printed per cell as a direct diagnostic.
- Caveat, disclosed: the simulator's vibration is white (RV2: real is coloured). The drag and wind headroom do not depend on the noise's colour to first order. They are re-checked on a few cells once V1 is in.

## Reading (`oh_summary`; fixed now)

- Per core cell and W (20, 50 m), the paired HL ratio with a 95 % CI:
  - the drag's headroom: L*(drag oracle)/L*(E1h);
  - the wind's headroom once the drag is right: L*(drag+wind oracle)/L*(drag oracle).
- Per oracle:
  - **HEADROOM** if in ≥ 2 of the 6 core cells the CI lower bound is above **1.15** at both W. More than 15 % longer safe distance is clearly available: that part is the next optimisation target.
  - **AT CEILING** if in every core cell and W the CI upper bound is below 1.15. Nothing worth working on is left in that part.
  - **SMALL / UNCERTAIN** otherwise.
- Also printed: medians, the O1 velocity error at the loss |v0| per flyer, losses of control.

## Pilot (pilot seeds 92101–92102; `OH_pilot.txt`)

- `e1ho_d`, `e1ho_w` (and `e1ho_n`, code check only) × light, moderate at 0.85 m/s²: 12 flights.
- E1h's pilot flights are O2's (`o2pilot_*`, identical code path, bit identity shown in O4's pilot).
- Its purpose:
  - the oracles act as intended. **Checked:**
    - the drag oracle's model at the loss equals the truth per unit mass (`em0`, seed 92103: [0.4281 0.3435 0.002705 0.001045] both);
    - the wind oracle sets the wind error at the loss to [0 0] (`ewl` / `ewl_or`, seed 92103);
  - no error;
  - `oh_summary` runs on real files.
