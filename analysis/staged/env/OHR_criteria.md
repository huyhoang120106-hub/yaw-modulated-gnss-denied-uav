# OHR criteria: headroom of E1h under the real coloured vibration, measured with oracles

The stage is a diagnosis (where is gain left?), not a gate. It replaces OH: the user stopped that run after V3, because its white-noise setting was not realistic (user 2026-11-17: "làm pan 2"). The reading rules are OH's, unchanged, and fixed here before any OHR flight beyond the pilot.

## Oracles (truth given to E1h for the measurement only; never an estimator)

| flyer | oracle | what it removes |
|---|---|---|
| `e1h` | none | the reference |
| `e1ho_d` | **drag**: at the calibration time, the truth drag law per unit mass at the estimator's mass; drag scale 1 with the floor uncertainty. Checked: the model at the loss equals the truth per unit mass (`em0`) | the drag-calibration error: the information limit of O4, and the form misselection seen in OH's pilot |
| `e1ho_dw` | **drag + wind**. The drag oracle, plus at the loss the wind set to the best predictor of the coming wind: the static state = the truth's 10 s low-pass, the gust state = 0. **And the covariance this implies:** the wind states uncorrelated with the others, the known mean at a variance floor of 10⁻⁴ m²/s², the gust state at the stationary variance of E1h's own measured gust model | compared with `e1ho_d`: the wind error at the loss, once the drag is right |

**Revisions from OH, disclosed:**
- The wind-alone oracle is dropped. A miscalibrated drag is compensated by the wind estimate, so resetting the wind alone breaks that balance.
- In OH's pilot, the drag+wind oracle without the covariance reset hurt (moderate 92102: 80 against 303 m), because the old cross-covariances pulled the wind back. The covariance is now reset.
- The noise oracle is not flown. Under coloured vibration the "true noise level" is not the best R for a per-sample filter: V3's E1j, with the right level, fused per sample, was ×0.22–0.67 of E1h.

## Flights (`ohr_cells`, `ohr_jobs`)

- Light, moderate × the real-vibration groups low / mid / high (V1), `tdb2a`, path and branch as G3d.
- **Seeds: dev block D, 92351–92400.** New; their purpose, the headroom, is written here before use.
- 3 × 6 × 50 = **900 flights** on the user's MATLAB (set `ohr`).

## Reading (`ohr_summary`, as OH; fixed now)

- Per core cell and W (20, 50 m), the paired HL ratio with a 95 % CI:
  - **drag's headroom:** L*(drag oracle)/L*(E1h);
  - **wind's headroom, once the drag is right:** L*(drag+wind)/L*(drag oracle).
- Per oracle:
  - **HEADROOM** if in ≥ 2 of the 6 core cells the CI lower bound is above 1.15 at both W. That part is the next target;
  - **AT CEILING** if in every core cell and W the CI upper bound is below 1.15;
  - **SMALL / UNCERTAIN** otherwise.
- Also printed: medians, |v0| at the loss per flyer, E1h's wind error at the loss (truth for logging), losses of control.

## Pilot (pilot seeds 92101–92102, mid vibration; `OHR_pilot.txt`)

- The three flyers × light, moderate: 12 flights (Octave).
- Its purpose:
  - the drag+wind oracle with its covariance does not hurt any more (against the drag oracle on the same seeds);
  - no error;
  - `ohr_summary` runs on real files.
