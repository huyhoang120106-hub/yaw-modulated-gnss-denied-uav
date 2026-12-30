# G4 criteria: honest prediction of the safe distance (E1h)

Fixed before the evaluation is run. The gate is `E1_gates.md` G4, unchanged:
- the vehicle believes it is safe when it is not (L̂ > L*) in ≤ 5 % of flights;
- the median L̂/L* ≥ 0.7.

User 2026-11-17: "làm g4 đi, đúng vào ko tốn tgian".

## No new flight

`g4_eval.m` reads the E1h flights already flown under the real coloured vibration:
- **fit set: V3's E1h flights** (dev block C, 92301–92350, 6 cells, 300 flights);
- **validation set: OHR's E1h flights** (dev block D, 92351–92400, same 6 cells, 300 flights).

E1h was not tuned on either block. The calibration is fitted on C and judged once on D.

## Prediction

- The **true L*_W** is the distance flown until the true error first exceeds W/2, as G3d.
- The **predicted L̂_W** is the distance flown until the filter's own 95 % position radius first exceeds W/2:

  r(t) = √(κ_W · c95 · λ_max(P_pos(t)))

  where:
  - P_pos is the filter's position covariance (1 Hz log `env.Pp`, linear interpolation);
  - c95 = 5.991 (χ², 2 dof, 95 %);
  - κ_W is a covariance scale per corridor width W (20, 50 m).
- **Why a scale per W.** The pilot (9 flights) showed the raw prediction too cautious at W 20 (median L̂/L* 0.40–0.57) and over-confident at W 50 (misses 20–25 %). The covariance grows with the wrong shape (the unmodelled wind drift after the loss). The vehicle knows its corridor, so a scale per W is usable in flight.
- **Fit.** κ̂_W is the smallest κ on a grid of 0.01–1000 with the pooled miss rate on the fit set ≤ 5 %.
- **Censoring.** A flight whose true error never reaches W/2 within the branch is never a miss (L̂ is capped at the branch) and is left out of the ratio.

## Decision (fixed now)

- **PASS** if on the validation set, at κ̂_W, at both W:
  - the pooled miss rate is ≤ 5 %;
  - the median L̂/L* is ≥ 0.7.
- Otherwise **FAIL**; hypotheses only, and the next step goes to the user.
- **Also printed:**
  - the raw rates (κ = 1);
  - the 95 % Wilson interval of the validation miss rate;
  - the rates per cell.

## Pilot (pilot files, development)

On the V12 / OHR pilot files (9 flights) the script runs and gives the readings above (FAIL, by too few flights and the shape). No number of the pilot enters the decision.
