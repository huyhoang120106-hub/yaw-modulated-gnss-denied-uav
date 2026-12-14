# RH development result (G3f seeds; no decision)

- Output: `RH_dev_output.txt`.
- Criteria: `RH_criteria.md`.

## The implementation is clean

- **(i)** All 85 flights in which E1hr kept candidate 1 equal E1h's flights exactly.
- **(ii)** All 279 flights have the expected number of completed rehearsals.

## What the rehearsal did

**It repaired E1h's low-vibration deficit.**
- E1hr / E1h is 1.29 / 1.29 in light wind and 1.19 / 1.16 in moderate wind, with CIs above 1.
- Against the best competitor, E1hr went from behind (0.79–0.87) to **level** (0.91–1.02).

**It kept the lead where E1h led.**
- Light wind, mid vibration: +10–13 % on E1h.
- Elsewhere E1hr / E1h is 0.99–1.05.
- E1hr is **not below the best anywhere**.

**It is not yet a win everywhere.**

| cells | E1hr / best |
|---|---|
| light wind, mid and high vibration | 1.31–1.41 (wins) |
| moderate wind, high vibration | 1.09 / 1.17 (W 50 wins) |
| low vibration | ~1 |
| moderate wind, mid vibration | ~1 |

By RH's decision rule (a win in all six cells) the design **as it is** would fail on the new seeds.

**The choice is weakly informed.**
- Every candidate is chosen in every cell, e.g. low vibration [13 13 13 11].
- In the pilot the candidates' scores differed by 3–8 %.
- Most of the gain at low vibration probably comes from simply leaving the measured model there (37 of 50 flights).

## Where the rest is (CE)

At low vibration the remaining gap to the ceiling is mainly **the state at the loss** (×1.44–1.83), then the drag (×1.14–1.30). The rehearsal only chooses the model after the loss; it does not touch the state.
