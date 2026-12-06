# CS criteria: the cluster map (②) and the safety map (③) of PLAN_v4, from E1h's own measurements

Fixed before the evaluation is run. User 2026-11-17: the estimator is good enough. Do not patch it; make the new, unsolved part: the vehicle knows which conditions it is in, how far it can fly safely, and when to turn back ("oke làm đi"). This stage is the 2D development of ② + ③. PLAN_v4: the official maps are built in 3D on the calibration seeds.

## Data (no new flight)

- **Training:** E1h's flights of V3 (block C) and OHR (block D).
- **Test:** E1h's flights of G3f (block E) and SC (block F).
- All are under the real coloured vibration. The test blocks share no seed with the training blocks.

## Cluster map (②)

**Features**, measured by the vehicle in the GNSS phase. They are what E1h computes in flight; no truth is used.
- log of its vibration level, s_meas = √(mean of its accelerometer noise estimate);
- log of its measured gust intensity σ̂_g and time constant τ̂_g (block ①, O2);
- the mean wind speed of its drag calibration, |ŵ_cal|.

**Classes:** the flight's condition, wind regime (light / moderate) × vibration group (low / mid / high): 6 classes.

**Classifier:** Gaussian Bayes with a pooled covariance (LDA, base MATLAB), with missing features marginalised; class priors from the training flights. It outputs P(class | features).

## Safety map (③)

- **Per class and W:** the empirical distribution of the true safe distance L* (W = 20, 50 m, as G3d) on the training flights. A flight whose error never reaches W/2 counts as safe up to its branch.
- **Guaranteed distance of a test flight:** the largest L with Σ_c P(c) F_c(L) ≤ 5 %. This is the class mixture under the vehicle's own class probabilities, so an uncertain class gives a cautious distance (PLAN_v4 ②–③).
- **Baselines:**
  - one fixed guaranteed distance for all conditions: the 5 % quantile of all training L* (PLAN_v4's "one fixed safe time");
  - the class oracle: the vehicle knowing its true class.

## Decision (fixed now)

- **PASS (CS)** if at both W, on the test flights:
  - the map's miss rate (L̂ > L*) is ≤ 5 %;
  - the paired HL ratio map / fixed has its 95 % CI above 1 (the map buys distance).
- Otherwise **FAIL**; hypotheses only.
- **Also printed:**
  - the classifier's test accuracy and Brier score against the prior;
  - the confusion matrix;
  - the miss rate and median L̂ per class;
  - the oracle's numbers.

## Pilot

On 11 pilot flights the script runs; its numbers are meaningless at that size.
