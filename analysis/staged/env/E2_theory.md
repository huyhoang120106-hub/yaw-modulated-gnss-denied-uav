# E2 theory: when should the wind law help? (predictions written 2026-12-04, before any RN result)

The user (2026-12-04): "lm hết đi" (theory before the results). Logged, not a gate (RN's gates are in
`RN_criteria.md`). Checked on RN's table (`lh_features_rn.csv`, flyers e2cm and e0cm, columns law_q, law_sig, nees60,
cls, the own-bound safe distance) by a script committed with this file's checks before the table arrives.

## Model

After the loss the filter predicts the wind with its process noise. Per horizontal axis, with the wind error
at the loss sigma_w0, a gust state Gauss-Markov (sigma, T) and a mean-wind random walk q, the position error
variance after t seconds is, for t >> T (standard results for an integrated random walk and an integrated
first-order Gauss-Markov process):

    var_pos(t) ~ sigma_w0^2 t^2 + 2 sigma^2 T t + q^2 t^3 / 3

At 5 m/s, L\* of 400-800 m means t = 80-160 s. With q = 0.05 m/s/sqrt(s) the last term alone is about 58 m (1 sigma)
at t = 160 s; with E0's nominal q = 0.01 (`params_default` e.q_wbar, ASSUMPTION) it is about 2 m. So:
- E0 (and e0cm) with its fixed nominal law **under-states** its error on days with q well above 0.01 (over-confident:
  its own-bound stop overshoots the true exit), and over-states it on calmer days (it stops too early).
- E2 sets q, sigma, T from the day's observed wind, so its bound should follow the true growth on every day.
- Accuracy changes less: the process noise only shifts the Kalman gain's split of the accelerometer residual
  between wind and velocity before the loss (sigma_w0); after the loss neither filter sees the wind.

## Predictions (e2cm against e0cm; the same mission, calibration and claim)

- **P1 accuracy:** L\* e2cm / e0cm, paired HL at W 200, all classes, point in [0.90, 1.15]; no class with CI lower > 1.2.
- **P2 self-knowledge grows with the wind:** the own-bound safe-distance ratio e2cm / e0cm (W 200) is larger in the
  strong class than in the light class (point estimates).
- **P3 honesty:** e0cm's rho(60) (median NEES60 / 1.386) rises from the light to the strong class; e2cm's rho(60) is
  closer to 1 than e0cm's in at least 2 of 3 classes.
- **P4 mechanism:** per segment, log(own-bound safe distance e2cm / e0cm) at W 200 has a positive Spearman
  correlation with |log(q_day / 0.01)|, q_day = e2cm's learned law_q (E2 helps most where the day's wind changes
  most unlike E0's nominal).
- **P5 over-confidence threshold:** on segments with law_q > 0.03, e0cm's NEES60 median > 2.1 (over-confident).

If P1 fails high (E2 much more accurate), the theory above under-states the pre-loss effect; if P2-P5 fail, E2's
self-knowledge claim is not supported by this mechanism, whatever LAW gives. Each outcome is reported.
