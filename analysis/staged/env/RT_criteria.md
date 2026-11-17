# RT criteria: the return rule (④), 2D development

Fixed before any RT flight beyond the pilot. The user, 2026-11-17, agreed the plan: read the three flagged sources first (done, `LIT_competitors.md`), then the return rule, then the fair comparison with each competitor's own maps, then 3D ("làm như này đi").

PLAN_v4 puts RT in 3D. This stage is the 2D development of it. The official rule is built and tested in 3D on the calibration and test seeds.

## The question

After the loss, the vehicle must decide **when to turn back**. A good rule turns as late as possible while still coming home.

Coming home means the true position is back in the GNSS zone, and the flying filter's own position error never exceeded W/2 inside the denied zone. This is the out-and-back counterpart of CS2's straight-line guarantee.

**The new physics (OHR's finding).** On a straight leg, a wind error is hidden by an accelerometer-bias error. The turn exposes it. So the return is not simply "twice the straight safe distance".

## Flights (`rt_cells`, `rt_jobs`; set `rt`)

- E1h flies; the 6 core cells (light, moderate × the real-vibration groups low / mid / high); G3d's path and branch.
- **The same seeds as CS2's data:**
  - **training** 92301–92400 (V3's block C and OHR's block D);
  - **test** 92401–92470 (G3f's block E and SC's block F).
- The straight branch (S0) is the earlier flight, reproduced. This is checked in the pilot: it must equal the stored G3f pilot flight.
- 170 seeds × 6 cells = **1020 flights** on the user's MATLAB.

**Return trials per flight** (`wpn_simulate` return mode `tgrid`):
- From the state at the loss, for each W ∈ {20, 50} m, the vehicle turns at time τ after the loss.
- τ is on the grid 0 (at once), 2, 4, 5, 6, 8, 10, 12, 15, 18, 22, 26, 30, 35, 40, 50, 60, 70, 80, 100, 120, 140 s, in order. The trials stop at the first failure.
- **The turn:** the reference speed goes from +5 to −5 m/s along the path in 10 s (minimum jerk, the mission turn of P2), and the heading is held. The vehicle flies back on its own estimate.
- **Success (ok):** the true along-track position is back before the entry edge, with no 1 Hz check in the denied zone where |p_true − p_hat| > W/2. Here p_hat is the flying filter's own estimate.
- **Not back** within 2τ + 20 s + 60 s: a failure.
- Up to the turn, each trial equals the straight branch: the noise is drawn per step before the flight.
- **The flight's first failing turn time:** τ_f (∞ if no grid trial fails).

## Revision after the pilot, before the large run (`RT_pilot.txt`)

**The problem.** In the pilot, one flight (92101, W 20) failed even at the earliest turn: its straight error passed 10 m at 14 s. Such a flight cannot come home by any rule. Counting it against a rule would:
- make the ≤ 5 % gate depend on the estimator's worst flights, not on the rule;
- push the calibrated rule to "always turn at once".

**The revision.**
- The grid starts at **0: turn at once**, the most cautious action possible.
- A flight whose earliest turn fails is **lost**. Lost flights are:
  - excluded from the calibration (scores and quantiles), from the rules' failure rates and from the depth ratios;
  - **counted and printed separately**, per W and per set.
- The rules' guarantee is therefore **conditional**: not home ≤ 5 % among the flights that can come home at all.
- The lost share is the estimator's limit. It is part of the later comparison with the competitors (Level 2).
- In GO, a lost flight that returns is not counted as the method's failure. A method that goes on with L* ≤ Z still fails.

## Rules compared on the test flights

All use only what the vehicle has in flight. A rule's turn time is rounded **down** to the grid (at least the grid's first value). It fails iff that turn time ≥ τ_f.

| rule | turn time |
|---|---|
| **R1, class + own covariance (proposed; CS2's method for the return)** | The first 1 Hz time t at which √(κ̂ · c95 · λ_max(P_pos(t))) > W/2, with P_pos(t) E1h's own position covariance on the way out. κ̂ is the smallest κ with Σ_c P(c\|x) (#{i ∈ c: κ_i ≥ κ} + 1)/(n_c + 1) ≤ 5 %, where κ_i = (W/2)² / (c95 · max over t < τ_f,i of λ_max) for a training flight; κ_i = −1 if no trial failed. P(c\|x) is CS's cluster map, unchanged |
| R2, own covariance only | As R1, with one class (no cluster map) |
| R3, class map | One turn time per class mixture: the largest grid t with Σ_c P(c\|x) (#{i ∈ c: τ_f,i ≤ t} + 1)/(n_c + 1) ≤ 5 % |
| R4, fixed | As R3, with one class: one turn time for all conditions (PLAN_v4's "one fixed safe time") |
| reference: PX4 timeout | Turn at 5 s: EKF2_NOAID_TOUT's default dead-reckoning limit (`LIT_competitors.md`; PX4 itself does not return, it only invalidates the solution) |
| reference: oracle | The last successful grid time before τ_f: the best a rule could do |

The (+1)/(n_c+1) term is CS2's finite-sample correction. Classes, features and the cluster map are CS's.

**The depth reached** of a rule is the true distance from the loss point at its turn time, on the straight branch.

## Decision (fixed now)

**PASS (RT)** if at both W, on the test flights:
- R1's failure rate (not home) is ≤ 5 %;
- the paired HL ratio of the depth reached, R1 / R3, has its 95 % CI **above 1**;
- the paired HL ratio R1 / R4 has its 95 % CI **above 1**.

Otherwise **FAIL**; hypotheses only.

**Also printed:**
- every rule's failure rate (Wilson CI) and median depth;
- R1's depth / the oracle's depth;
- per test class, the failure rate and median depth of R1 and R3;
- **the cost of the turn:** the median ratio of the oracle's turn time to the straight-line safe time T*_W (CS2's L* in time). Without the exposure the ratio would be about 0.5;
- the score self-check of CS2 (in time, so the decreasing straight-line distance does not affect it).

## Go on or return (second decision; added before any large run, user 2026-11-17)

User 2026-11-17: the ideal system decides correctly whether to **return or go on to the destination** ("phán đoán quay về hay đi tiếp đến mục đích chuẩn"). It needs no extra flight: the straight branch (S0) tells whether going on reaches a destination at distance Z.

**The setting.**
- At the loss, the destination (GNSS again) lies Z ahead.
- Z ∈ {50, 100, 200, 400} m is a RANGE: a reported sensitivity range, with no single assumed value. The vehicle knows Z from its mission.

**The decision at the loss.**
- **Go on** if the method's guaranteed straight distance L̂ ≥ Z.
- **Otherwise return** by the method's return rule.

**Outcome.**
- **reached:** it went on and the true straight safe distance L* > Z (or the flight is censored beyond its branch);
- **not home:** it went on with L* ≤ Z, or it returned and the return failed;
- **home:** it returned safely.

**Methods, each a pair (straight guarantee, return rule), corrected as CS2:**

| | straight guarantee | return rule |
|---|---|---|
| **P (proposed)** | CS2's L̂ (class + own covariance) | R1 |
| Cov | E1h's covariance with one κ | R2 |
| C | CS's class-quantile map | R3 |
| F | one fixed distance | R4 |

**DECISION GO: PASS** if at both W:
- P's not-home rate is ≤ 5 % at every Z;
- the reached rate pooled over the four Z values, P − C and P − F, each has its paired bootstrap 95 % CI **above 0**. The bootstrap is over the test flights: 2000 resamples, stream seed 92401.

Otherwise **FAIL**.

**Also printed per Z:** each method's go, reached and not-home rates, and the share of flights for which going on was possible.

Both decisions (RT, GO) are reported. Neither replaces the other.

## Pilot (pilot seeds 92101–92102, light wind, mid vibration; `RT_pilot.txt`)

Purpose:
- the S0 branch equals the stored G3f pilot flight (`g3fpilot_*_cle1h_*`);
- the trials run and stop at the first failure;
- the run time;
- `rt_eval` runs on real files.
