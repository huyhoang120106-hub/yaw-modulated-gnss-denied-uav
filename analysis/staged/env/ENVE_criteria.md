# ENV-E criteria (pilot): the candidate "kdhold" in closed loop

Committed before any ENV-E flight except the one smoke flight described at the end. A **pilot** in Octave (cloud), dev seeds, no gate. It decides whether kdhold goes into a full MATLAB stage.

## Why (after ENV1d)

ENV1d (`ENV1d.md`) measured, in closed loop:
- **E0** (fixed drag coefficient) over-estimates its speed in turbulence: the vehicle flies 7–26 % slower than commanded. That along-track bias is its main error.
- **kdall** (drag scale estimated over the whole flight) removes the bias, and its deviation at 300 s is 0.4–0.7× E0's. But it loses control in 8 flights (all in calm or synthetic turbulence), it is worse than E0 at T50 under drag-model error, and its early error is not monotone.
- **kd** (scale released at the loss) is never worse than E0 at T25 / T50 / T100, but keeps E0's speed bias and is worse at long range.

Hypothesis from ENV1d: after the loss, the drag scale and the wind are not separately observable. Any update of the scale then moves along an unobservable direction; in closed loop that feeds back through the controller.

## The candidate

**kdhold:** the drag scale is estimated **while GNSS is available** (as kdall), and becomes a Schmidt consider state **from loss detection on**. Its value is frozen and its covariance is kept.

- It keeps what makes kdall good: the scale learnt against GNSS removes the speed bias.
- It removes what the hypothesis blames: scale updates with no GNSS.
- It is the one timing not yet tested. kd holds then releases; kdall never holds; kdwin holds, releases, then holds again.
- It has no tunable parameter.

This design was derived from the ENV1d dev results; that is disclosed. The estimator is confirmed only on held-out seeds.

Code: `wpn_simulate`, `opt.env.main = 'kdhold'` (`C.kd_hold`), bank member `kdhold` (`env_post`).

## Design

Closed loop, heading held, 300 s after the loss, seeds 92101–92108 (N = 8 per cell).

- **Cells:** light (MoTUS) and moderate (WFIP2) at 5 m/s; calm at 10 m/s and von Kármán 0.5 m/s at 5 m/s. kdall diverged in the last two.
- **Flights per (cell, seed):**
  - kdall flying (passive kdhold, E0);
  - kdhold flying (passive E0);
  - E0 flying (passive kdall, kdhold) in calm and von Kármán only. In light and moderate wind the E0-flown flights of the ENV-D pilot are the reference: same seeds, platform and branch length.

## Readings (paired by cell and seed, HL ratio with 95 % CI; reported, no gate)

- T25, T50, T100 and the deviation at 120 and 300 s: kdhold flying / kdall flying, and kdhold flying / E0 flying.
- Diverged flights per flying estimator.
- True ground speed up to T50 relative to the commanded speed.
- Passive kdhold on kdall's flight / kdhold flying (the proxy check).

**kdhold goes to a full MATLAB stage** if, pooled over the cells, both hold:
- T50 kdhold / kdall has an HL ratio ≥ 1.00;
- the deviation at 300 s, kdhold / kdall, has an HL ratio ≤ 1.15.

Otherwise it is reported as a negative pilot, with cause hypotheses only.

## Smoke (Octave, before this file; seed 92101, light, 5 m/s, 120 s; one flight, disclosed)

kdhold flying:
- drag scale 2.202 at 1, 60 and 120 s after the loss: frozen, as intended;
- deviation 7.5 / 46.4 / 42.0 m at 30 / 60 / 120 s.

For comparison, the earlier smoke on the same seed gave 46 m at 120 s with kdall flying and 206 m with E0 flying.
