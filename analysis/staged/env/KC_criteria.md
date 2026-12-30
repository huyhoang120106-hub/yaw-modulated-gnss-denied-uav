# KC criteria: confirm the KS anomaly's mechanism on more segments (diagnosis)

Written 2026-12-02, before any KC flight. The user: "làm đi". Follows `KS_debug.md`. That found the anomaly on one segment (seed 92781) with oracles: the drag-scale uncertainty in the accelerometer measurement routes the wind into the gust state while GNSS is there. KC checks that it holds on more segments with the real calibration (no oracle). **Diagnosis only: no method is chosen here.**

## Flights (Octave, mechanics as MATLAB; numbers are Octave's)

The 10 strong-wind dev segments with the lowest seeds, 92781 excluded: 92751–92760. YC mission, calibrated drag (E2 YC), no oracle. Four variants:

| set | flyer | claim | drag-scale path in the accelerometer measurement |
|---|---|---|---|
| kcs1 | e2k1 | 1 % | kept (as KS) |
| kcs8 | e2k8 | 8 % | kept (as KS) |
| kcn1 | e2k1 | 1 % | cut (`dbg_kdpath` 'nomeas') |
| kcn8 | e2k8 | 8 % | cut |

- 40 flights in total.
- The diagnostic log (`dbg_log`) is on in every flight.
- Scripts: `experiments/p2/kc_run.m` (one flight per call, skips files that exist) and `experiments/p2/kc_eval.m`.

## Measures (per flight)

- **G:** the largest gust-state magnitude at the final entry, divided by the law's σ (E2's own).
- **e30, e60, e200:** true position error 30, 60 and 200 s after the final entry.
- **L\*100, L\*200:** as AP_EXPORT, from the env log.
- **NEES at 60 s.**

## Reading (fixed now)

**M-gust (the mechanism on real calibrations):**
- kcs8 has G > 3 in at least 6 of 10 flights;
- kcn8 has G > 3 in at most 2 of 10.

**M-claim (the claim's effect is through the measurement path):**
- the median of L\*200(kcs1) / L\*200(kcs8) is at least 1.3;
- the median of L\*200(kcn1) / L\*200(kcn8) is between 0.8 and 1.25.

**Logged:**
- the median of L\*200(kcn8) / L\*200(kcs1), against the best KS setting;
- e30, e60 and e200 per variant;
- NEES at 60 s.

**Conclusions:**
- **Both labels met:** the mechanism is confirmed on real calibrations. Next: fix criteria (F1 / F2 + the bias re-initialisation, `KS_debug.md`), then MATLAB.
- **Either label not met:** the one-segment finding does not generalise. Report it, with hypotheses only.
