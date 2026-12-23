# Why E2 falls behind the clean-compass PX4 in strong wind (diagnosis, 2026-12-23)

Asked by the user ("Lm đi", 2026-12-23): diagnose on the dev records before S8. No flight, no change of any estimator, criterion or frozen scale. Everything here was looked at AFTER the results; it generates hypotheses and corrects an error, it is not evidence for the paper.
Data: 1 Hz records of the 139 dev flights (runs c0d 51024195443, fc 51114189364), confirmed on the 597 S7 flights of S7b / S7d. Scripts: `analysis/diag_strong/`.

## Answer
1. **The clean-compass PX4 (`e0p_def_cm`) was given more information than E2. My error in `FC_criteria.md`.** It gets a perfect three-axis magnetic field; E2, IAE and VB get one heading angle. A three-axis field also shows the tilt about East,
   the main source of the North velocity error after the loss. Test: the advantage must sit on the North axis only.

   | drift after the loss, rms per axis | E2 | PX4 clean, 3 axes | E2 / PX4 (90 %) |
   |---|---|---|---|
   | S7, 9 s, North | 0.92 m | 0.36 m | **2.54 [2.38, 2.73]** |
   | S7, 9 s, East | 1.03 m | 1.01 m | 1.01 [0.92, 1.12] |
   | S7, 15 s, North | 2.61 m | 0.77 m | **3.37 [3.14, 3.63]** |
   | S7, 15 s, East | 2.79 m | 3.28 m | 0.85 [0.78, 0.93] |

   Dev, 9 s: the ordinary-compass PX4 against the clean one is 2.17 [1.86, 2.48] on North and 1.06 on East: the same filter, only the compass differs. Rough estimate of a PX4 with the same heading as E2 (HYPOTHESIS; its North drift
   replaced by an East drift of the same class): median distance to 10 m error in strong wind 113 m, against 135 m with three axes and 120 m for E2.
   So "E2 is behind PX4 in strong wind (0.954)" compares unequal sensors. The ordinary-compass `e0p_def` errs the other way (soft iron and motor field that E2's heading does not have). **No PX4 variant flown so far has exactly E2's sensors.**
2. **E2 has a real weakness of its own in strong wind.** On the East axis, where the compass does not matter, E2 / PX4 in strong wind is 1.47 at 9 s and 1.23 at 15 s (light 0.66 and 0.56, moderate 0.84 and 0.72).
3. **One cause found: the learned law throws the fast gusts away.** The law fit has a free "white noise" term. In strong wind it takes the gusts faster than about 1 s for sensor noise (0.54 m/s, against 0.24 in light wind) and the filter never
   hears of them. Variance of the true wind change against the learned law (median):

   | lag | 1 s | 2 s | 5 s | 20 s |
   |---|---|---|---|---|
   | light | 1.6 | 1.4 | 1.1 | 0.9 |
   | moderate | 1.8 | 1.5 | 1.1 | 1.0 |
   | strong | **3.9** | 2.7 | 1.8 | 1.3 |

   Refitting the true dev wind plus GNSS-speed noise gives the same "noise" (0.22 / 0.40 / 0.58 against 0.24 / 0.37 / 0.54 in flight), so it is wind, not a sensor. E2 then reads fast gusts as motion of the drone: its position estimate jumps by metres within seconds.
4. **How much a repair could give (HYPOTHESIS, one-axis model on the real dev wind):** fixing the noise term to the known GNSS-speed noise instead of leaving it free lengthens the median distance by about 3-5 % in strong wind, 4-7 % in moderate, 1-5 % in light. It does not explain all of point 2.

## Rejected on the way
- "E2 trusts the drag too much because its own bound is too tight": in strong wind error / own sigma is 0.9-1.1, honest.
- "The fast gusts spoil the accelerometer bias before the loss": in the model the acceleration error at the loss is the same for every law.
- Oracle flights with the drag measurement off or the wind noise doubled (`c0e`) are worse in every class: dropping the drag is no cure.

## Not explained
The East error of E2 at 5-9 s in strong wind (before the drag has weight in the model). It needs the full sensor stream of a few flights, which is not recorded.

## Proposal (user decides)
1. New rival `e0p_def_hd`: PX4 with the clean compass and heading-only fusion, an official PX4 setting (EKF2_MAG_TYPE 1; `E0P_spec.md` lines 215 and 291): the same information as E2. `e0p_def_cm` stays in every table, labelled "three-axis field, more information than E2".
2. E2 v6: the law fit with the white term fixed to the known GNSS-speed noise. No new state, no tuned number. The constant-law twin is refitted the same way, so it gets the same benefit.
3. One dev run with criteria written first; v6 replaces v5 only if it is better in strong wind and not worse elsewhere. Then S7 for the new flyers, then S8.
