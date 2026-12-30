# AB result: ablation of E1h on G3f's own flights (diagnosis)

- Criteria: `AB_criteria.md` (d11199d).
- User's MATLAB, 600 flights paired with G3f's.
- Output: `AB_output.txt`.

## Findings

**1. Without its gust measurement, E1h equals the best competitor in every cell.**
- E1h-no-gust / best is 0.91–1.03 everywhere, with CIs around 1.
- So E1h's noise awareness does what IAE-R / VB's learned R does. It is necessary (below), but **not what makes E1h win**.

**2. The gust measurement (σ and τ identified in flight) is all of E1h's lead.**
- At mid and high vibration it HELPS in every cell and W: removing it costs 10–31 % (no-gust / E1h 0.69–0.90).
- That is exactly E1h's margin over the competitors there.

**3. At low vibration the gust measurement does not help, and points to hurting.**
- Without it, E1h is 9–24 % farther (no-gust / E1h 1.09–1.24).
- The CIs touch 1, so the label is NEUTRAL by the fixed rule.
- **This is the root cause of E1h's deficit at low vibration** (−13 to −20 % against the best): E1h-no-gust is level with the best there.

**4. The noise awareness is essential under the real vibration.**
- Without it, E1h collapses at mid and high vibration (×0.11–0.19).
- Without it, E1h also loses at light wind, low vibration (×0.46–0.60).
- 121 losses of control.

## What it means

**E1h's one real advantage is the gust model measured in flight.** It is also the part with no prior art (`LIT_competitors.md`, part 2).
- It wins where it helps (mid and high vibration).
- It fails to help at low vibration, which leaves E1h at par or slightly below there.

**To win everywhere, the gust model must help at low vibration too.** The ceiling says there is room there (CE: ceiling / best 1.5–1.8).

## Next (no flight): why the measured gust model does not help at low vibration

`ab_diag` pairs E1h with E1h-no-gust per flight and relates the log ratio to:
- E1h's measured σ, τ and vibration;
- the wind and velocity errors at the loss of both.

Questions:
- Is the loss concentrated where τ (or σ) is measured shortest (smallest)?
- Is it a smooth function of the vibration level (a crossover)?
- Does the gust measurement worsen the wind or velocity estimate at the loss only at low vibration?

**Hypotheses** (not tested):
- (a) The structure function of E1h's own wind estimate measures the gusts the filter can track. At high vibration that is what the filter needs. At low vibration the filter tracks more of the true gusts, and the measured model, smaller and faster, is then too small for it.
- (b) The coloured vibration's slow part leaks into the wind series and biases τ short at low vibration.

**Prior art in our own history.** ENV-G's khgm chose the gust intensity by the likelihood of the filter's innovations, and lost to kdall (`ENVG.md`). It was white vibration, with no noise awareness and τ fixed, so it is not this design. A likelihood-based gust identification is one candidate fix, to be weighed against that record.

## ab_diag result (`AB_diag_output.txt`)

**1. The gust measurement HURTS when the vibration is very small, and helps everywhere else.**
- At the lowest quintile of the measured vibration (s_meas < 0.17 m/s², nearly all low-vibration flights), E1h / no-gust is 0.72 [0.62, 0.86] at W 20 and 0.71 [0.59, 0.86] at W 50.
- Above it, 1.13–1.39, rising with the vibration.

**2. The measured gust model is almost the same at every vibration level.**
- σ is 0.62 / 0.63 / 0.65 m/s in light wind (low / mid / high), and 1.01 / 1.09 / 1.01 in moderate wind.
- τ is a little shorter at low vibration: 5.5 against 7.0–7.4 s in light wind.
- So hypothesis (b), a measurement biased by the vibration, is **weak**. The same model helps at high noise and hurts at low noise.

**3. It does not act through the state at the loss.**
- The wind error at the loss is the same with and without it.
- The velocity error at the loss is slightly worse with it in every cell, also where it helps (0.35–0.53 without, 0.37–0.61 with).
- Its benefit comes after the loss.

**4. Small σ and long τ are where it helps most.** By quintile, the lowest σ gives 1.71 / 1.51 and the longest τ gives 1.41 / 1.50.

## Reading

The useful gust model depends on the **noise level**, not only on the wind.
- With a large (coloured) accelerometer noise, a gust model **smaller** than the nominal lets the filter reject the vibration it would otherwise read as wind. That is E1h's gain.
- With a small noise, the drag channel sees the true gusts, and the same small model makes the filter too slow to follow them.

The structure function of the wind estimate measures the wind. It does not measure **which model makes the dead reckoning drift least**, and that is what the safe distance depends on.
