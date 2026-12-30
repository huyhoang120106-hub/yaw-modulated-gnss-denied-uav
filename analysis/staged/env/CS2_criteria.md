# CS2 criteria: the cluster map's class combined with E1h's own covariance per flight

Fixed before the evaluation is run. It follows CS (FAIL), by the user's choice (a), 2026-11-17: "a đi". It tests CS's hypothesis H3: the condition class explains the median safe distance, and the flight's own covariance explains the tail.

The estimator is not changed. No new flight.

## Data (as CS)

- **Training:** E1h's flights of V3 (block C) and OHR (block D).
- **Test:** E1h's flights of G3f (block E) and SC (block F).
- Classes, features and the cluster map (the LDA, P(class | features)) are exactly CS's.
- L*_W (W = 20, 50 m) is CS's: a loss of control before the loss gives 0, and a flight never crossing W/2 is censored at its branch.

## The method (`cs2_eval.m`)

**Prediction from the covariance (as G4 / G4b).** L̂_W(κ) is the distance flown when the filter's own 95 % position radius √(κ · c95 · λ_max(P_pos)) first exceeds W/2. It uses the 1 Hz log `env.Pp`, linear interpolation of the radius, c95 = 5.991, and is capped at the branch.

**Score of a training flight.** κ_i is the largest scale at which that flight is still a miss: a miss is L̂(κ) > L*, so a miss happens exactly when κ ≤ κ_i.
- κ_i = (W/2)² / max over [0, L*] of c95 λ_max.
- A censored flight: κ_i = −1, never a miss.
- A loss of control before the loss (L* = 0): κ_i = ∞, always a miss.

**Scale of a test flight.** κ̂(x) is the smallest κ with

Σ_c P(c | x) · (#{i in class c: κ_i ≥ κ} + 1) / (n_c + 1) ≤ 5 %.

- It mixes over the vehicle's own class probabilities, as CS, so an uncertain class gives a cautious scale.
- The (+1)/(n_c+1) term is the split-conformal finite-sample correction (Vovk, Gammerman & Shafer 2005; Angelopoulos & Bates 2023). It is CS's hypothesis H1, applied here from the start.
- If no κ meets it, L̂ = 0.

So the class sets **how much to trust** the covariance, and the covariance sets **when this flight's own uncertainty grows**.

## Comparators (the same finite-sample correction for all)

| name | guaranteed distance |
|---|---|
| **CS map (corrected)** | CS's class-quantile map: the largest L with Σ_c P(c) (#{L_i < L, uncensored, in c} + 1)/(n_c + 1) ≤ 5 % |
| **fixed (corrected)** | one distance for all conditions: the same with one class |
| covariance, one κ (printed) | E1h's covariance with one corrected κ for all flights |
| covariance, G4b groups (printed) | one corrected κ per group of the measured vibration s_meas (G4b's groups) |
| CS2 class oracle (printed) | CS2 with the true class |
| CS map uncorrected (printed) | CS's numbers, for the record |

## Decision (fixed now)

**PASS (CS2)** if at both W (20, 50 m), on the test flights:
- CS2's miss rate (L̂ > L*, uncensored) is ≤ 5 %;
- the paired HL ratio CS2 / CS map (corrected) has its 95 % CI **above 1**;
- the paired HL ratio CS2 / fixed (corrected) has its 95 % CI **above 1**.

Otherwise **FAIL**; hypotheses only.

**Also printed:**
- the miss rate (Wilson CI) and the median L̂ of every comparator;
- the median L̂/L* of CS2 and of the CS map;
- the miss rate and the median L̂ per test class.

## Pilot

The script runs on the pilot flights (OHR and V12 pilots as training, G3f pilot as test). Its numbers are meaningless at that size.
