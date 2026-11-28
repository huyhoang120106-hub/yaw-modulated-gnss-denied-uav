# OC criteria: do the filters know their own error once GNSS is gone? (diagnosis, no new flights)

Written before the script is run on any NM file. The advisor (2026-11-28) judged E1hd a set of borrowed blocks ("ghép") and asked for depth in one algorithm. The user agreed to test the root claim of the proposed direction **before** writing any new algorithm.

## The claim under test

Every adaptive filter here learns its noise from **one-step** residuals (one GNSS fix at a time): IAE-R, VB (Mohamed & Schwarz; Särkkä & Nummenmaa) and E1h's noise estimate. What drives the error without GNSS is model error (drag law, wind change) that **accumulates over tens to hundreds of seconds**. One-step residuals barely see it.

**Prediction.** On the final pass, each filter's own position covariance P stays honest over a few seconds, but grows far too slowly compared with its true error over the outage. The filters are overconfident, and increasingly so with time since the loss.

- **If the claim holds:** the next step is to learn the filter's process noise from multi-step drift (the rehearsals) inside the EKF. That would replace E1h's noise estimate, the gust-model choice and the drift correction.
- **If the claim fails:** that direction is dropped. Hypotheses only; the user decides the next step.

## Data (already flown; nothing new)

- NM steps 1 and 2: G3f's 6 cells × dev block I, seeds 92601–92650 × 8 flyers (`nm_*` files, `NM_criteria.md`).
- Each file logs, at 1 Hz after the first loss, the flyer's position error vector `S.env.ev` and its position covariance `S.env.Pp` (P_NN, P_NE, P_EE; rows of the flyer, bank index j: `2j+(1:2)`, `3j+(1:3)`) on the final pass (`o.S.env` of the 'nm' leg).
- The estimator never reads truth; truth enters only this log.

## Metric (`oc_nees`, `oc_summary`)

- **Time after the final entry:** τ = t − (t_entry − t_loss). This is the same origin as L* (`nm_summary` `lfin`).
- **NEES** at τ ∈ {5, 30, 60, 120} s: the sample nearest τ (within 0.5 s); NaN if absent (branch ended, or member stopped).
  NEES(τ) = e' P⁻¹ e, with e the 2-D position error and P the 2×2 position covariance.
- **Consistency ratio** per (cell, flyer, τ): ρ(τ) = median over flights of NEES(τ) / 1.386 (the median of χ²₂).
  - A consistent filter has ρ ≈ 1.
  - ρ = 2 means the filter's variance is about half of what its error needs.

## Rule (fixed now; no loosening after the numbers)

**Condition 2's reference was revised after the pilot, before any run on the NM files:** it is ρ_G, not ρ(5). See "Revised after the pilot" below; that revision is the rule that was applied.

**The claim holds (PASS)** if at least 4 of the 5 one-step learners (E1h, IAE-R, IAE-R(s), VB, VB(s)) each meet both conditions in at least 4 of the 6 cells:
1. ρ(60) ≥ 2: overconfident one minute into the outage;
2. ρ(60) / ρ(5) ≥ 2: the overconfidence grows with the horizon, i.e. it is not a constant miscalibration that one-step adaptation would already fix.

Otherwise **FAIL**.

## Logged, not judged

- ρ(30) and ρ(120);
- the share of flights with NEES(60) > 5.99 (χ²₂ 95 %; 5 % if consistent);
- median |e| and median √trace P at 60 s;
- the same numbers for E0 (PX4), E1hd and E1hdc;
- whether ρ(60) is larger at low vibration than at high (hypothesis H1 of NM step 2).

## Revised after the pilot (before any run on the NM files; disclosed)

**Pilot.** Dev seed 92401, light wind, low vibration; E1h and IAE-R flown on Octave (set `ocpilot`, outside block I). The script reads the files; the logged error equals the L* log.

**What it showed about the measurement.** In the last ~18 s before the entry, while GNSS is still there, both flyers' errors grow together from about 2.5 to 5 m with P unchanged. This is the GNSS receiver's own slow error, which no filter can see. So the error at τ = 5 s carries that offset, and ρ(5) is not a short-horizon, one-step reference as intended.

**Change.** In condition 2 the reference is **ρ_G** instead of ρ(5).
- ρ_G = the median NEES / 1.386 over every 1 Hz sample of the GNSS phase from 60 to 1 s before the entry, pooled over the flights. This is how consistent the filter is while it still has GNSS.
- Condition 2 is now ρ(60) / ρ_G ≥ 2.
- The thresholds (2 and 2) and the counts (4 of 6 cells, 4 of 5 flyers) are unchanged. ρ(5) stays logged.

## Platform

Run on the user's MATLAB on the existing NM files (`summaryoc`). The script is first checked on Octave on a pilot flight (dev seed 92401, outside block I).
