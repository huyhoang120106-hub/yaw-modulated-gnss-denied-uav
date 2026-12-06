# ENV-F criteria (diagnosis): why is the drag scale that kdall learns 2–3× the true one?

Committed before any ENV-F flight. One smoke flight (dry10, seed 92101, 5 s branch) was started at the same time to check that the code runs; its output was not read before this commit, and it is disclosed in the result. A **diagnosis** in Octave (cloud), dev seeds, no gate. It changes no estimator and decides nothing on its own: it says what kdall's drag scale absorbs, so that the user's own estimator can be designed against the cause.

## Why (evidence already in the MATLAB results, dev)

Drag scale learnt by kdall, median over seeds at 60 s after the loss (`env1b_tables.md`, `env1c_tables.md`):

| truth wind | kdall | true scale |
|---|---|---|
| calm | 1.12 | 0.87–1.18 (estimator D2 = truth × (1 ± 0.15)) |
| steady 5 m/s, no turbulence | 0.98 | same |
| Dryden σ 0.2 m/s (mean 2 m/s) | 1.52 | same |
| Dryden σ 1.0 m/s | 2.64 | same |
| von Kármán σ 0.5 m/s | 2.73 | same |
| measured, light / moderate / strong | 2.0–2.3 / 2.0–2.2 / 2.9–3.4 | same |

- Without turbulence the learnt scale is right. With turbulence it is 1.5–3.4× too large, and it keeps rising after the loss.
- So the scale does not estimate the drag. It absorbs something turbulence does to the drag measurement model.
- The same scale, multiplied into the controller's drag feed-forward and into the speed estimate, is what makes kdall better than E0 in turbulence (ENV1d, ENV-E). Knowing what it absorbs is the condition for designing an estimator that is not kdall.

## Hypotheses and how each is tested

| | hypothesis | test | prediction if true |
|---|---|---|---|
| H0 | the trigger is turbulence, not the mean wind | truth winds calm, steady 2 m/s, steady 5 m/s against Dryden / von Kármán | no inflation without turbulence (including steady 2 m/s, the mean of the Dryden cells) |
| H1 | rectification: the mean of a quadratic drag under random gusts exceeds the drag of the mean | analytic, 1 + (σ_a² + σ_b²/2)/V² (Gaussian gusts, second order, V the Taylor air speed) | the predicted excess is of the size of the inflation |
| H2 | wrong gust time scale: the filter's gust correlation time is L / (mean wind speed), the truth's is L / (air speed) | member **kdtau**: kdall with τ = the truth turbulence's L / V (oracle on a truth *parameter*; synthetic winds only) | kdtau's scale is right |
| H3 | the gust state and the scale trade against each other | member **kdng**: kdall with no gust state | kdng's scale is right (or: worse, if the gust state is what limits the inflation) |
| H4 | the gust model is too narrow | member **kdg4**: kdall with the gust intensity × 4 (ENV1c component) | kdg4's scale is right |

## Design

- Replay (truth controller), heading held, 5 m/s, 60 s branch. The readings are at the loss: the GNSS phase is what kdall learns from.
- Truth winds:
  - synthetic, from `env_run`: calm; steady 2 and steady 5 m/s; Dryden σ 0.2, 0.5, 1.0 m/s and von Kármán σ 0.5 m/s, all three with a 2 m/s mean;
  - measured: light (MoTUS calibration days).
- Seeds 92101–92108 (N = 8 per cell); 64 flights.
- Members on the same flight: kdall, kdtau, kdng, kdg4. Light wind has no kdtau: the measured wind has no Taylor time constant.
- Code: `env_member` cases `kdtau`, `kdng`; the true scale is logged (`r.params.kd_true`); `envf_cells`, `envf_jobs`, `envf_summary`.

## Readings (reported per cell)

- **Inflation** I = median over seeds of (scale at the loss / true scale) − 1, per member. "At the loss" is the first 1 Hz sample after it; the scale is the mean of x and y.
- Paired HL ratio, member / kdall, with 95 % CI.
- The analytic rectification excess (H1), median over seeds.

## Diagnostic rules (fixed now)

| rule | holds if |
|---|---|
| R1: turbulence is the trigger (H0) | kdall's I ≤ 0.15 in calm, steady 2 and steady 5, **and** I ≥ 0.30 in dry05, dry10 and vk05. Separately reported: steady 2 inflated (I ≥ 0.30). |
| R2: rectification explains it (H1) | the predicted excess ≥ 0.5 × kdall's I in each of dry05, dry10, vk05 |
| R3: the gust time scale explains it (H2) | kdtau's I ≤ 0.15, or ≤ 1/3 of kdall's, in each of dry02, dry05, dry10 (Dryden: L / V is the truth's exact time constant) |
| R4: the gust state causes it (H3) | kdng's I ≤ 0.15, or ≤ 1/3 of kdall's, in each of dry02, dry05, dry10. Separately reported: the gust state limits it (kdng's I > kdall's in all three). |
| R5: the gust model is too narrow (H4) | kdg4's I ≤ 0.15, or ≤ 1/3 of kdall's, in each of dry02, dry05, dry10 |

- More than one rule can hold. If R2–R5 all fail, the result is "**not explained by H1–H4**", reported as such, with the readings.
- The light-wind cell is reported for kdall, kdng and kdg4. It enters no rule: its turbulence has no known Gaussian or Taylor description.
- Nothing is changed after the results: no threshold, cell or member.
