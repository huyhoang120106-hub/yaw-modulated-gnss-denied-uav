# S3b result: PASS (G1 2/3, G2 6/6); 2026-11-30, user's MATLAB

Criteria: `S3b_criteria.md` (S3's rules). Output: `S3b_output.txt`. All 150 E2 v2 files and all S3 files present.

## Verdict (VERIFIED, from `S3b_output.txt`)

- **G1 honesty: PASS**, 2 of 3 classes. ρ(60) of E2 v2: light 1.06, moderate 1.24, strong 2.99 (bound [0.67, 1.5]).
- **G2 L\*: PASS**, 6 of 6 points.
- **S3b PASS.** By the criteria, E2 v2 replaces E2 as ours (also in SD, fixed in `SD_criteria.md`).

## Numbers (VERIFIED)

| class | ρ(60) E2 v2 / E2 | E2 v2 / best competitor, W 20 | W 50 | E2 v2 / E2, W 20 | W 50 | E2 v2 / E1h q ×10, W 20 | W 50 |
|---|---|---|---|---|---|---|---|
| light | 1.06 / 1.40 | 1.19 [1.03, 1.41] | 1.38 [1.15, 1.69] | 1.04 [0.96, 1.16] | 1.09 [1.00, 1.22] | 1.02 [0.94, 1.15] | 1.03 [0.90, 1.21] |
| moderate | 1.24 / 1.60 | 1.21 [1.07, 1.41] | 1.47 [1.25, 1.81] | 1.05 [1.00, 1.14] | 1.07 [1.00, 1.19] | 1.02 [0.95, 1.08] | 1.06 [0.99, 1.20] |
| strong | 2.99 / 2.71 | 1.10 [0.97, 1.22] | 1.17 [1.03, 1.33] | 1.07 [1.01, 1.15] | 1.03 [0.98, 1.12] | 0.99 [0.92, 1.06] | 0.94 [0.80, 1.03] |

- **Farther than the best competitor:** the 95 % CI is above 1 in 5 of 6 points (all but strong W 20).
- **Against the best hand-set constant (E1h q ×10):** level. Point estimates 0.94–1.06, every CI contains 1.
- **Strong wind:** still overconfident (2.99), as is every flyer (best 2.24, E1h q ×10).
- **The laws at the entry (medians):** q nearly unchanged in moderate and strong wind (0.081 vs 0.079; 0.098 vs 0.097), higher in light wind (0.104 vs 0.091); s_n larger in every class (0.23–0.35 vs 0.00–0.18); T shorter in light wind (5 vs 16 s).

## Why (HYPOTHESES, not yet checked)

- **H1 as written in S3 (smoothing hides q, so q is too small) is NOT supported by the medians:** in moderate wind ρ(60) fell from 1.60 to 1.24 while the median q stayed at 0.08.
- **Hb. E2 v2's errors are smaller, not its covariance larger.** L\* is 3–9 % longer than E2's (ratios 1.03–1.09), i.e. its position error grows more slowly; with a similar P, ρ falls. Check: `s3b_diag` (paired |e| and √trace P at 30/60/120 s, E2 v2 / E2).
- **Hc. The law differs per segment though the medians agree** (e.g. in the windiest segments of a class). Check: `s3b_diag` (paired law ratios, share of segments with a higher q).
- **Hd. Strong wind: the remaining overconfidence is not the wind law** (every flyer is overconfident there). Not checkable from these files alone.

**The Octave pilot (3 flights) had suggested little change. 150 flights show a clear change in ρ; three flights were not enough to judge, as the criteria said.**
