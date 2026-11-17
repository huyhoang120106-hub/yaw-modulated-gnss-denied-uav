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
