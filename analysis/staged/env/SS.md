# SS: does learning the wind pay when the drone flies straight and steady after the loss? - result (2026-12-29)
Rules: `SS_criteria.md`, committed with the tools in 47d34cc before any filter saw a cut. Run 52587734677 (stage D, 20 parts, all green, once, no repair). Judged once with `ss_eval.py --stage dev`. Table: `SS_dev_outages.csv.gz` (log ids and numbers only). Main numbers recomputed with separate code: equal to the last printed digit.

## Reading (Section 3): **STOP**
Error at 40 s of the better constant law over E2: **0.983 [0.872, 1.090]**, 1.05 was needed. The other constant law gives 1.029, also below. **Stage T is not run, no new log goes to a filter, and learning the wind is dropped as a main contribution.**

**Checks C0-C5: all PASS.** 98 steady outages of 42 dev vehicles; the compass rule takes out 7, the 3 m rule 5; **86 outages, 36 vehicles judged**.

| Error over E2, every vehicle once | 20 s | 40 s | 60 s |
|---|---|---|---|
| **Constant law from dev logs** | 1.022 [0.955, 1.092] | **0.983 [0.872, 1.090]** | 1.084 [0.988, 1.194] |
| Constant law from S7 | 1.066 [0.993, 1.149] | 1.029 [0.934, 1.124] | 1.088 [0.998, 1.192] |

E2 is the better one on exactly 18 of 36 vehicles at 40 s (constant law from dev logs). Hover 1.003 (19 vehicles), moving 0.947 (27 vehicles).

**Beside it (no reading, dev vehicles, not a blind test), error at 40 s over E2:** IAE 1.219 [1.022, 1.456], VB 1.223 [1.041, 1.450], Crocoll 1.459 [1.242, 1.761], PX4 1.467 [1.214, 1.764]. Median error of E2 at 20 / 40 / 60 s: 5.8 / 20.1 / 33.7 m.

## What it says
- **Shown:** the 1.12 [1.03, 1.23] seen on 2026-12-29 was picked as the best of 33 cells and did not come back on other stretches of mostly the same drones. That is what a lucky cell looks like.
- **Shown before and again here:** E2 as a whole filter drifts less than the four published rivals, also in straight and steady flight.
- **Not shown:** that learning is useless. The interval still allows anything from 13 % worse to 9 % better; and these logs have no calibration leg (no figure eights) before the cut, unlike the mission of the simulation.
- **For the paper:** learning the wind is reported as a gain in simulation with measured wind (S8: 1.084 at +-10 m, 1.26 at +-25 m) that did not appear on recorded real flights (RF 0.94, SS 0.98). No further search for a kind of flight in which it wins.
- **For the idea of an intermittent velocity sensor:** a gap of that sensor is the same situation as this one, so it should not be started with learning the wind as its new part.

## Alternative contribution: first quick look at the literature (2026-12-29, 6 OpenAlex queries, titles and three abstracts only; not a review)
Question of the alternative: how far can a multirotor go without GNSS and camera, what limits it, and can its self-reported error be trusted, on recorded flights of many real drones. Nothing found that answers it at this scale. Nearest:
- GateIO (Zenodo 2026, 10.5281/zenodo.22853977, not peer reviewed): learned dead reckoning, 11.2 m mean drift after 10 s, five flights of one platform; its author states that it gives no uncertainty. Read on 2026-12-30 (public code and preprint, read only, not run): no wind, no drag, no stopping rule. Its own error figure (11.2 m) may be cited; its ratio to the classical baselines (7.5 x) should not be, because the published per-sequence table holds errors for holding the last velocity of up to 1135 m in 10 s, and in the code the baselines scale a velocity that is already in m/s.
- LACT (arXiv 2612.24805): many flight logs, but for sorting faulty logs, not for navigation.
- Dynamic-model-aided navigation of a multirotor (IEEE Access 2019, 10.1109/access.2019.2955756): one vehicle, propeller speeds.
A proper review is still needed before this becomes the claim of the paper.
