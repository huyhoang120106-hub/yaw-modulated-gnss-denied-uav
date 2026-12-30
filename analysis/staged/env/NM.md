# NM step 1 result (development, no gate; dev block I, 92601–92650)

Read as fixed in `NM_criteria.md`, on **all flights after the revision of the return** (`NM_output.txt`). The first reading, before the revision, is in `NM_output_first.txt` (16–22 % of the light-wind flights had no final pass).

**Check of the revision:** the two cells where no flight needed it (moderate wind, low and high vibration) give exactly the numbers of the first reading.

**Final pass reached:** 0.98–1.00, except moderate wind at mid vibration (0.93: 3 flights). The return went on back to GNSS in 0–22 % of the flights (light wind 16–22 %).

## 1. What the rehearsals add (E1hd / E1h): the review's question

| cell | W 20 | W 50 |
|---|---|---|
| light, low vib. | **1.23 [1.07, 1.41]** | 1.06 [0.89, 1.25] |
| moderate, low vib. | **1.24 [1.09, 1.40]** | **1.20 [1.10, 1.35]** |
| light, mid vib. | 1.09 [0.97, 1.22] | 0.99 [0.84, 1.13] |
| moderate, mid vib. | **1.26 [1.09, 1.42]** | **1.15 [1.01, 1.31]** |
| light, high vib. | **1.15 [1.03, 1.29]** | 1.05 [0.90, 1.23] |
| moderate, high vib. | **1.24 [1.08, 1.43]** | **1.21 [1.07, 1.38]** |

- **The rehearsals lengthen the final pass by 15–26 %** where the CI is above 1: 7 of 12, below nowhere.
- **Moderate wind:** all 6 above.
- **Light wind:** above at W 20 at low and high vibration; level at W 50 (0.99–1.06), and at mid vibration.
- Hypothesis for light wind at W 50: there L* is 150–210 m, i.e. 30–42 s, beyond the 30 s rehearsals; the correction there is the learned curve's last segment carried on.

## 2. Open against closed loop (E1hdc / E1hd)

0.91–1.02, every CI contains 1. Flying the rehearsals closed loop does not help on this mission.

## 3. The variant for step 2: the rule is ambiguous (disclosed)

The rule reads "the one with the larger median L* over the 12 (cell, W) pairs". Read two ways:
- **pair by pair:** E1hd larger in 5, E1hdc in 4, 3 ties → E1hd;
- **median of the 12 medians:** E1hd 118.0 m, E1hdc 118.5 m → E1hdc.
They disagree by 0.5 m: the two variants are level. The paired ratio E1hdc / E1hd is below 1 in 9 of 12 points, every CI containing 1. **The choice goes to the user** (proposal: E1hd, the simpler one, which flies the mission plan unchanged).

## 4. Logged

- Loops: 4 (the cap) everywhere: the settling rule never stops the figure-eight earlier.
- Drag fit ok in every flight.
- |b_a error| at the entry 0.26–0.63 m/s² (an effective bias; it also absorbs drag-model error).

## What follows (to be confirmed by the user)

Step 2 (the four competitors and E0, 1500 flights) against the chosen variant; then the ceiling of the final pass (oracle) and the safety map.
