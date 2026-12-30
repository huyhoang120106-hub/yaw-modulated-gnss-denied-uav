# Stage ENV-E pilot result: kdhold in closed loop (Octave, dev seeds 92101–92108, N = 8 per cell) — decision **GO**, with two findings that weaken the case

Criteria: `ENVE_criteria.md` (996c284). Summary script `enve_summary.m` (bc76da0), written before any ENV-E result was read.
- 80 flights, all flown. The first run was cut at 73 of 80 by the background time limit; the last 7 were resumed with the same code.
- E0-flown flights in light and moderate wind are those of the ENV-D pilot, as planned. Cross-check: kdall flying gives the same deviation in ENV-E and ENV-D on all 16 common flights (maximum difference 0 m).
- Pilot only: no gate, small N. Octave, not the official platform.

## Pre-registered decision

| reading (pooled over the 4 cells, HL [95 % CI]) | limit | value | |
|---|---|---|---|
| T50, kdhold flying / kdall flying | ≥ 1.00 | 1.01 [1.00, 1.12] (23 pairs) | pass |
| deviation at 300 s, kdhold / kdall | ≤ 1.15 | 0.96 [0.83, 1.05] (30 pairs) | pass |

**Decision: GO** by the committed rule. Read the two findings below before acting on it.

## Readings

**kdhold flying / kdall flying:**

| cell | T25 | T50 | T100 | deviation at 120 s | deviation at 300 s |
|---|---|---|---|---|---|
| light 5 m/s | 1.00 [1.00, 1.25] | 1.00 [0.96, 2.16] | 1.02 [0.98, 1.10] | 1.03 [0.71, 1.14] | 0.78 [0.45, 1.18] |
| moderate 5 m/s | 1.00 [1.00, 1.00] | 1.00 [1.00, 1.55] | 0.99 [0.96, 1.21] | 1.00 [0.93, 1.09] | 1.05 [0.99, 1.17] |
| calm 10 m/s | — (2 pairs) | — (both censored) | — | 1.03 [0.99, 1.09] | 1.08 [0.98, 1.20] |
| von Kármán 0.5 m/s | 0.91 [0.73, 1.02] | 1.06 [0.95, 1.24] | 1.00 [0.93, 1.20] | 0.95 [0.71, 1.18] | 0.77 [0.58, 1.35] |
| **pooled** | 1.00 [0.97, 1.00] | 1.01 [1.00, 1.12] | 1.00 [0.98, 1.05] | 1.02 [0.97, 1.05] | 0.96 [0.83, 1.05] |

**Against E0 flying (pooled):**

| | T25 | T50 | T100 | deviation at 120 s | deviation at 300 s |
|---|---|---|---|---|---|
| kdhold / E0 | 1.61 [1.34, 2.09] | 1.63 [1.39, 2.01] | 2.12 [1.66, 2.71] | 0.41 [0.31, 0.57] | 0.43 [0.32, 0.58] |
| kdall / E0 | — | 1.50 [1.27, 1.84] | — | — | 0.45 [0.32, 0.62] |

**Medians per cell** (T25 / T50 / T100 [s]; deviation at 120 / 300 s [m]; true ground speed up to T50 over the commanded speed):

| cell | flying | T25 / T50 / T100 | deviation 120 / 300 s | speed ratio |
|---|---|---|---|---|
| light | kdhold | 28 / 89 / 273 | 44 / 116 | 0.98 |
| | kdall | 28 / 49 / 263 | 46 / 127 | 0.99 |
| | E0 | 26 / 42 / 81 | 124 / 433 | 0.91 |
| moderate | kdhold | 29 / 75 / 216 | 72 / 199 | 0.99 |
| | kdall | 29 / 52 / 223 | 74 / 173 | 0.99 |
| | E0 | 27 / 37 / 58 | 196 / 471 | 0.93 |
| calm | kdhold | 300 / 300 / 300 (censored) | 9 / 20 | 1.00 |
| | kdall | 300 / 300 / 300 (censored) | 9 / 19 | 1.00 |
| | E0 | 96 / 194 / 300 | 21 / 65 | 1.02 |
| von Kármán | kdhold | 40 / 96 / 184 | 59 / 227 | 0.97 |
| | kdall | 44 / 93 / 178 | 77 / 343 | 0.95 |
| | E0 | 24 / 43 / 86 | 165 / 627 | 0.80 |

- **Proxy check:** T50 of kdhold passive on the kdall-flown flight / kdhold flying is 1.00 [0.99, 1.02] (22 pairs). Passive kdhold on kdall's flight is a valid proxy.
- **Diverged flights:** kdhold 1, kdall 1, E0 0. Both are the same flight (calm, seed 92108), and both diverge **before the loss** (finding 2).

## Finding 1: kdhold is not distinguishable from kdall in this pilot

- Every pooled kdhold / kdall interval contains 1. The largest differences (deviation at 300 s in light wind 0.78 and von Kármán 0.77) have intervals that contain 1; in moderate wind and calm air the point estimate is on the other side (1.05, 1.08).
- The gain over E0 is the same for both (T50 about 1.5–1.6×, deviation at 300 s about 0.43–0.45×). It comes from what kdhold shares with kdall: the drag scale learnt while GNSS is available. The speed ratio returns to 0.97–1.00 for both.
- So the pilot supports "learning the scale with GNSS is what matters". It does **not** show that holding the scale after the loss matters, in either direction.

## Finding 2: the divergence happens at take-off with GNSS available, not after the loss

The flight that diverges (calm, seed 92108) was rerun with a diagnostic print (patched copy, not committed):
- It diverges **9.5 s after the start**, 560 s before the loss, with GNSS available.
- At that time the estimated drag scale is negative, (−0.21, −0.70), with a standard deviation of 0.008; the wind estimate is (8.2, 7.6) m/s in calm air; the true ground speed is 50 m/s.
- kdhold and kdall are the same filter until the loss, so kdhold diverges identically. **Holding the scale after the loss cannot remove this failure.**

**A logging error hid this.** A branch started from a diverged trunk stopped at once and overwrote the divergence time with the loss time. The flight was therefore counted as "diverged 0.0 s after the loss".
- Fix (this commit): the first divergence time is kept. Only the logged time changes; the two affected pilot files were regenerated, and every reading above is unchanged.
- **Correction to `ENV1d.md`:** all 8 kdall divergences there have T25 = T50 = T100 = 0 exactly, which is the signature of this overwrite. They are very likely take-off divergences too. That cannot be confirmed from the cloud: the MATLAB random streams differ. The 2 divergences with kd flying have T > 0 and are genuine post-loss events (kd equals E0 before the loss).
- **Withdrawn:** the ENV1d hypothesis that kdall's divergences come from the unobservable (scale, wind) direction *after the loss*. Not one confirmed kdall divergence happened after the loss. The only post-loss divergences are kd's two.

**Cause hypotheses (untested):**
1. The scale is free from the first second with a broad prior, while the vehicle is hovering or just accelerating. At near-zero air speed the quadratic drag carries no information on the scale, so the start-up transient (attitude and bias alignment) is absorbed by the scale and the wind states.
2. A negative scale turns the drag feed-forward of the controller into positive feedback; the flight then runs away.
3. The scale has no positivity constraint. A published VDM implementation would normally start the scale estimation in cruise, or bound it. So part of this failure may be **our implementation of the competitor**, not the published method. Counting these 8 flights against kdall may be unfair to it.

## What this means (dev, pilot)

1. **The rule says GO, but kdhold as it stands is not yet a contribution.** It performs as kdall does, shares kdall's take-off failure, and differs by one switch. A reviewer would read it as kdall.
2. **The kdall divergences need a fair re-statement.** Before any closed-loop claim against kdall, the start-up of the scale estimation has to be handled the same way for every estimator that learns the scale (kdall and kdhold): for example a released-in-cruise start or a positivity bound. That choice changes the competitor, so it needs its own committed criteria.
3. **What stands, on the evidence so far:**
   - the replay bias (ENV-D, ENV1d V1);
   - E0's along-track speed bias in turbulence, and its removal by a scale learnt against GNSS;
   - the scale update *after* the loss adds little in 300 s (this pilot), and kd's release at the loss gave the only genuine post-loss divergences (ENV1d).

**Stop here.** The next stage is the user's decision.
