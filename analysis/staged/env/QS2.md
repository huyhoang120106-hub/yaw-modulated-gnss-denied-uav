# Stage QS2 — result (2026-12-05)

Criteria: `QS2_criteria.md` (commit 639bf73, before the run). Output: `QS2_output.txt`. Script: `experiments/p2/qs2_diag.m`.

## Verdict

| rule | number | result |
|---|---|---|
| QS2-0 mapping (both pilot files: \|tau*\| ≤ 1 s, one clear peak) | tau* = 0.00 s on both; c(tau*) 0.964 / 0.961; max c beyond 10 s 0.333 / 0.331 | PASS |
| QS-INFL (rho_strong > 1.5 AND > rho_light) | rho_strong 1.67, rho_light 2.49 | FAIL |
| QS-TRUE (0.67 ≤ rho_strong ≤ 1.5) | rho_strong 1.67 | FAIL |

So the stage gives **neither** verdict. H-qstrong as stated (inflation specific to strong wind) is NOT supported:
the ratio law_q / q_true is not larger in strong wind than in light wind. Nothing changed.

## What the numbers show

- The mapping is right. QS's FAIL came from comparing with the instantaneous truth. Against the truth averaged
  over the same 0.2 s block, the correlation rises from 0.84 / 0.92 (N / E) to 0.970 / 0.959 at lag 0. The
  same lag 0 holds on the 8 side files (other strong segments, e2cm wide loop): c(tau*) 0.906–0.977. Hypothesis H-QS0a of `QS.md`
  holds; H-QS0b (a time error) is rejected.
- E2's observation error is a near-constant offset, not a random walk. On the pilot the offset is
  −0.38 / −0.57 m/s (N / E); the error's own q is 0.008. On the side files the offsets are −0.98 to +1.24 m/s per axis and
  q_err is 0–0.039.
- On the 15 interim segments, rho (median law_q over median q_true, truth on the pilot's times) is
  light 2.49, moderate 1.71, strong 1.67. The two other windows give light 1.61 / 4.50, moderate Inf / 38.8,
  strong 1.77 / 1.71.
- Applying the law or not barely changes it: law_q of e0cm and e0cmq5 differ from e2cm by a median 1.6 %.

## Limits (why this is a direction, not a claim)

- The flights' own sample windows for the 15 segments are not in the cloud; the truth uses the pilot's times
  (65–406 s). q_true moves a lot with the window (92663: 0.000 / 0.129 / 0.000), and it is often 0 at the fit's
  bound, so the ratio of medians is fragile, worst in moderate.
- On the one flight where the windows match exactly (pilot 92754), law_q 0.068 is BELOW q_true 0.078.
- n = 5 per class.

## Hypotheses (not tested; no fix)

- H-qall: E2's q tends to be higher than the wind's own q in every class, by about 1.7–2.5 in the median here.
  The cause is not the observation error (its q is near 0). A candidate is the fit itself: on a 340 s window with lags up to 300 s,
  slow gust variance that one Gauss–Markov term cannot hold goes into the random walk. Testing it needs the
  flights' own windows (the user's r4 files) or new cloud flights, in a new stage.
- e2cm's loss to e0cmq5 in strong wind (`RN_interim.md`) then needs another cause; candidates are the size of
  law_q itself (strong median 0.121 vs PX4's fixed 0.05) in the own bound, and the n = 5 noise.

## Critique (short debate)

- For H-qall: in all three classes the median law_q is above the median q_true, in every window that gives a finite ratio.
- Against: q_true at 0 in 5 of 15 segments on the pilot window shows the fitter's q is poorly set on ~340 s;
  the same is true of law_q, so the two are noisy alike, and the one exact-window case goes the other way.
- Synthesis: no claim. Port nothing from this to 3D yet. If the user wants the answer, the clean test is the
  exact windows (the r4 files of the 15 segments, or the full RN run when it ends).

## Addendum 2026-12-05: wrong branch for the window (found while checking the mission for the user)

`qs_diag` / `qs2_diag` read the E2 samples from `r.mis.S0` (the branch that flies straight on from the first loss, no
return), whose samples end at the loss (65–406 s on the pilot). The flown mission, and what `ap_export` (hence the
interim `law_q`) uses, is the return-and-re-enter branch `r.mis.mr` (leg 'nm'): on the pilot, loss 406.9 s, detection
407.0 s, turn back with the nose held, GNSS regained 416.6 s, re-learning (figure-eight) for 180 s, final entry 921.7 s.
Its E2 samples run 65–921 s (one gap at the outage) and its law is sig 1.07, T 2.34, q 0.108, not q 0.067.
- QS2-0 (the mapping) is not affected: it is a property of the sample stamping, the same in both branches.
- The interim comparison (rho) used truth on 65–406 s against laws fitted on about 65 s → entry. The windows do not
  match. **The rho numbers and H-qall are not reliable.** The verdict "neither" stands as the committed rules gave it,
  but it says nothing firm. A correct check needs each flight's own sample times from the `mr` branch (the user's r4
  files), in a new stage with its own criteria.
