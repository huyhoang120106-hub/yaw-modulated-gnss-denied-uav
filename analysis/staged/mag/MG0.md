# MG0 result — magnetic total field as a map (criteria `MG0_criteria.md`, commit 1a43746)

Run 2026-12-13, local Python (log analysis, no flight simulation), `experiments/mag/mg0_px4logs.py`,
60 public Pixhawk 4 quadrotor mission logs (seed 92951). Per-log table kept in the scratchpad only.

| item | number |
|---|---|
| logs sampled / parsed / eligible (≥ 50 revisits, ≥ 200 pairs at 10–30 m) | 60 / 47 / 14 |
| median repeatability sigma_rep (same spot, ≥ 30 s apart) | 793 nT |
| median spatial signal S (10–30 m) | 638 nT |
| median R = S / sigma_rep | 1.05 |
| usable (R ≥ 3) | 2 / 14 = 14 % (below 40 m: 2 / 10) |
| median height above start | 29 m |

**Verdict: WEAK** (rule: GO ≥ 30 %, WEAK 10–30 %, NO-GO < 10 %).

Hypotheses only (no change made):
- H-self: the same spot repeats to only ~800 nT, far above the sensor's own noise, so the vehicle's own field
  (motor currents, heading-dependent calibration error) dominates.
- H-heading: in survey patterns the 10–30 m pairs are mostly adjacent lines flown in opposite headings, so S
  may itself be partly heading error, not ground field; the two usable logs may be overstated.
- A usable map would need the motor/heading part removed (current compensation, mast-mounted magnetometer),
  which is a hardware and calibration study, not a quick estimator change.
