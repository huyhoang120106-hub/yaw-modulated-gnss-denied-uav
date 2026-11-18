# RE criteria: E1he, E1hd with more rehearsal data from the same flight

Written before any RE flight beyond the pilot. It follows the RD development (`RD.md`). The user, 2026-11-18, chose option 2 ("làm phần 2 đi").

## Why

**In moderate wind, E1hd is only slightly ahead of the best competitor.**
- Low vibration: 1.03 / 1.07; mid vibration: 1.05 / 1.11.
- The CIs include 1.

**The drift correction is trusted less there.**
- The median predictive factor in moderate wind is 0.40–0.52 at low vibration, against 0.71 in light wind.
- Stronger gusts make a single 30 s rehearsal noisier.
- Every 30 s gives few rehearsals: a mean of about 10 per flight, and 5 in the curve.
- The curve stops at 30 s, while L* at W 50 is 140–330 m (28–66 s at 5 m/s). Beyond 30 s the correction is extrapolated.

**The change is the same method with more data from the same flight.** No new model, no new parameter fitted to the result.

## E1he (bank member `e1he`; E1G_PARAMS `reh_every_e`, `reh_chk_e`, `reh_nd_e`)

E1he is E1hd with:

| setting | E1hd | E1he |
|---|---|---|
| rehearsal start | every 30 s | **every 10 s** (rehearsals overlap) |
| rehearsal length | 30 s | **60 s** |
| checkpoints | 10, 20, 30 s | **10, 20, … 60 s** |
| drift curve | last 5 rehearsals | **last 15** (the same 150 s span of start times) |

**The gust-model choice** uses the same score as E1hd (the mean log error over a rehearsal's checkpoints), over the completed rehearsals.

**The predictive factor uses only rehearsals that ended before the one it predicts started.**
- Overlapping rehearsals share data, so predicting a rehearsal by one that overlaps it would not be a real out-of-sample test.
- For E1hd (back to back) this rule selects every earlier rehearsal, so E1hd is unchanged by the code change. E1hd's development files stay valid.

**The four requirements of RH still hold.**
- A clone gets no GNSS.
- GNSS is used only for the scores and the learned drift.
- All clones start from one state.
- Only rehearsals completed before the loss count. A 60 s rehearsal still running at the loss is discarded, so the last 60 s before the loss give no rehearsal.

**Cost.** Up to 6 rehearsals × 4 candidates = 24 clones at once. The run time is measured in the pilot.

## Development on the G3f seeds (block E; set `re`; no decision)

- 300 flights of E1he, paired with E1hd (set `rd`), E1hr, E1h and the competitors' G3f flights.
- `rh_summary('re')` prints:
  - checks (ii) and (v): the counts are expected to be floor((t_loss − 65 − 60)/10) + 1, or one fewer;
  - the factors;
  - E1he / E1hd and E1he / best per cell and W.

**What is read:**
- whether E1he is ahead of E1hd in the moderate-wind cells, without falling below E1hd elsewhere (no cell and W with E1he / E1hd CI below 1);
- then whether it wins against the best in more cells than E1hd.

**The decision flyer for block G is chosen from these two readings before any block-G flight:** E1he if it is ahead of E1hd without falling below anywhere, E1hd otherwise. It is written into `RD_criteria.md`'s decision section before the run.

**Caution.** These seeds have been looked at in CE, AB, RH and RD. RE's numbers on them develop the design and decide nothing.
