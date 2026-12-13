# RC criteria: is there room in E1h's process noise? (room check, not a method)

Written before any RC flight beyond the Octave pilot. It follows OC (`OC.md`, PASS): the one-step learners, E1h among them, are 2–20× overconfident one minute into the outage.

**Why this check.** The proposed direction is to learn the process noise from multi-step drift (the rehearsals). Learning a setting can only help if some setting helps. So first: does any fixed process-noise setting give E1h a longer L* on the final pass?
- If none does, learning it cannot help either, and the direction stops here.
- This is an oracle-style check (the settings are tried with the outcome known), not a method.

## Literature, checked before this (2026-11-28)

Tuning Q with simulated GNSS outages, scored by the drift, is **known** for INS/GPS:
- Goodall & El-Sheimy (Calgary, ISPRS proceedings) tune the EKF while navigation data is collected, with the reward "the negative average of several simulated GPS outage drifts over a fixed outage length". They also compare P with that drift.
- Multi-step prediction-error identification of noise covariances is also known: Dunik & Simandl (IFAC 2008); the multi-step autocovariance of ALS (Odelson, Rajamani & Rawlings, Automatica 2006).

What may still be ours must be stated narrowly after RC, if RC shows room: in-flight, after the loss, from closed-loop rehearsals, on the model-error channels of a drag-aided multirotor (mean wind, drag law). It must be compared against the one-step learners on the same flights. That claim is not made here.

## The settings (`rc_cells`, members `e1hq*`)

E1h unchanged except the standard deviation of its process noise on:
- the **mean wind** (states 13:14; q_wbar = 0.01 m/s/√s, "truth mean is constant"), or
- the **velocity** (states 3:4; q_v = 0.02 m/s²/√Hz, "drag and tilt linearisation"; the channel through which a drag-law error enters).

| member | wind | velocity |
|---|---|---|
| e1hqw3 | × 3 | × 1 |
| e1hqw10 | × 10 | × 1 |
| e1hqv3 | × 1 | × 3 |
| e1hqv10 | × 1 | × 10 |
| e1hqwv3 | × 3 | × 3 |

- Upward only: OC found the covariance too small.
- The same NM mission, cells and seeds as NM step 1 (dev block I, 92601–92650), paired with step 1's E1h files.
- 5 × 6 × 50 = **1500 flights**.

## Rule (`rc_summary`; fixed now)

**Metric.** L*_W on the final pass as NM (W = 20, 50 m; floor 1 m). For each setting and (cell, W) point: the paired HL ratio setting / E1h.

1. **Selection, half A (seeds 92601–92625):** the setting with the largest median HL over the 12 points is chosen.
2. **Verdict, half B (seeds 92626–92650; not used to choose):**
   - **ROOM** if the chosen setting's HL > 1 in at least 8 of the 12 points **and** the median of its 12 HL ≥ 1.10.
   - Otherwise **NO ROOM**.

## Logged, not judged (all 50 seeds)

- every setting / E1h (median HL);
- the chosen setting's median L*, and its ρ(60) against E1h's (OC's ratio);
- the chosen setting / E1hd and / the best competitor of NM step 2 (paired HL, 95 % CI).

## What follows (to the user)

- **ROOM:** design the in-flight estimator of that setting from the rehearsals (criteria first). Compare it against E1h, E1hd and the one-step learners on new seeds.
- **NO ROOM:** the process noise is not where L* is lost. Hypotheses only.

## Pilot (Octave, dev seed 92401, light wind, low vibration; e1hqw10, e1hqv10)

Purpose: the members run the NM mission; the scaling reaches the filter (its covariance at 60 s grows against E1h's pilot flight of the same seed, set `ocpilot`); the run time.

Result (one flight each; not a reading):
- Both members run the NM mission: regained without the fallback, entered, final pass flown.
- The scaling reaches the filter. √trace P at 60 s after the entry:
  - E1h: 13.3 m;
  - e1hqw10: 41.6 m;
  - e1hqv10: 23.7 m.
- NEES(60): 5.0 / 1.4 / 5.1.
- Wind error at the entry: 1.33 / 2.39 / 0.73 m/s.
- Run time 862–890 s per flight on this platform (E1h 795 s).


**Erratum (2026-12-13, wording only, no threshold or method change):** line 13 calls ALS a "multi-step autocovariance". Odelson et al. (2006; tech-report version read in full) use the autocovariance of the one-step innovation at lags 0..N−1 (eq. 6–9, p. 4); the multi-step prediction-error method is Duník & Šimandl (2008).
