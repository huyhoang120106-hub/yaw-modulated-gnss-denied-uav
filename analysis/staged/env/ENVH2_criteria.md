# ENV-H2 criteria: why ENV-H's V0 failed, then ENV-H on new dev seeds

Committed before any ENV-H2 flight. The user chose this step (option 1 in the ENV-H report, 2026-11-13).

This is a diagnosis in Octave (cloud) on dev seeds only. It has no gate and changes no estimator.

## Why

ENV-H was INCONCLUSIVE (`ENVH.md`). Its V0 check failed: 3 late E0 medians in two synthetic-wind cells (steady5, vk05) differ from ENV-G, while kdall matches everywhere. Three hypotheses were written down:

- **H-a**: floating-point differences from multi-threaded BLAS under load, amplified by the closed loop.
- **H-b**: a different but deterministic arithmetic path after the reinstall.
- **H-c**: the new error-split log changes the flight.

ENV-H's own numbers stay INCONCLUSIVE whatever this stage finds. They are not re-decided.

## Common settings

- Every ENV-H2 flight runs with `OMP_NUM_THREADS=1` and `OPENBLAS_NUM_THREADS=1`, with at most 4 flights at a time on the 4 cores.
- Flights, winds, path and estimators are as in ENV-H: closed loop, 5 m/s, 300 s branch.
- Code: `envh2_cells`, `envh2_compare`, `envh_summary` (with the new optional set and seeds arguments; the computation is unchanged).

## Part A: V0 diagnosis (32 flights)

The 16 E0-flying flights of steady5 and vk05, seeds 92101–92108, flown twice:

| set | code | log |
|---|---|---|
| `envh2a` | this commit | error-split log on |
| `envh2b` | 4e69234 (the ENV-G code, in a git worktree; data shared) | no error-split log |

"Identical" means bit-identical (`envh2_compare`): the main filter's logged branch (t, d, e, ev, Pp) and the divergence time.

| reading | comparison | role |
|---|---|---|
| **X2** | `envh2a` ≡ `envh2b` for all 16 | **check: the log does not change the flight (H-c)** |
| X1 | `envh2a` vs the ENV-H files (default threads) | reported: is the thread count or the run part of the difference (H-a) |
| X3 | per-cell E0 medians of `envh2b` vs the committed ENV-G output (`envh_v0.py` lines for steady5, vk05) | reported: does the ENV-G code reproduce ENV-G on this machine (H-b) |

How to read it:
- **X2 FAIL** → H-c holds: the log changes the flight. This is a bug. Stop: Part B is not run, and the bug is reported without a fix.
- **X2 PASS, X3 mismatch** → the ENV-G numbers cannot be reproduced on this machine even with the ENV-G code (H-b, or H-a in the ENV-G run). The rebuilt setup is consistent with itself, which is what Part B needs.
- **X2 PASS, X3 match, X1 different** → the thread setting changes the late flight (H-a). Part B runs with one thread, as fixed above.

Part B starts only if X2 PASSES.

## Part B: ENV-H on new dev seeds (112 + 14 flights)

- All ENV-H cells (7 winds × {E0, kdall flying}), seeds **92109–92116**, set `envh2`, 112 flights.
- The 14 flights of seed 92109 flown a second time, set `envh2r`.

### Checks

| check | condition |
|---|---|
| V0 (revision 2) | X2 PASS (Part A) **and** `envh2` ≡ `envh2r` for all 14 flights of seed 92109 (bit-identical) |
| V1 | as ENV-H: median share of the corrections (3), kdall at T50, pooled over the turbulent cells, ≤ 0.20 |

If V0 or V1 fails, Part B is **INCONCLUSIVE**.

### Decision

Unchanged from `ENVH_criteria.md`: the same split, the same readings, and the same thresholds (`root_min` 0.50, T50 at 50 m). It is read on **kdall flying, at T50, pooled over the turbulent cells** (dry05, dry10, vk05, light, moderate) of seeds 92109–92116 only.

| median share | root | direction (proposed to the user, not started) |
|---|---|---|
| (2b) ≥ 0.50 | the wind change after the loss | estimate what is measurable, bound what is not |
| (1) ≥ 0.50 | the air-velocity / drag model | drag identification (yaw excitation) |
| (2a) ≥ 0.50 | the wind error at the loss | separate wind and drag in the GNSS phase |
| none | mixed | reported; the user decides |

Also reported:
- kdall's κ, with the ENV-F note if it is below 0.5;
- the same readings for E0;
- side by side with the ENV-H descriptive numbers (seeds 92101–92108), which are labelled descriptive.

No next stage is started from this result. It goes to the user.

## Commands

The env line is `E = OMP_NUM_THREADS=1 OPENBLAS_NUM_THREADS=1`.

- Part A, current code: `E octave --eval "...; [~,ca,sa]=envh2_cells(); env_run(p, 2, 'envh2a', ca, sa, {}, 1000, [], [])"`, with p = 1, 2.
- Part A, old code: in a worktree of 4e69234 whose `results` is linked to this repository's `results`, run the same with `[c,s,e]=envg_cells()` restricted to the main `std` and the winds steady5 and vk05, set `envh2b`.
- Compare: `envh2_compare('envh2a','envh2b',ca,sa)` and `envh2_compare('envh2a','envh',ca,sa)`.
- Part B: `[c,~,~,sb,sr]=envh2_cells(); env_run(p, 4, 'envh2', c, sb, {}, 1000, [], [])`, with p = 1..4. Then `env_run(1, 1, 'envh2r', c, sr, ...)`.
- Then `envh2_compare('envh2','envh2r',c,sr)` and `envh_summary([], v0, 'envh2', sb)`.

## Revision 1 (2026-11-13, before any ENV-H2 result): Part B dropped

The user dropped Part B. Under the fixed table, ENV-H's kdall shares already read as "mixed → the user decides": air 0.38, wind at loss 0.40, wind change 0.15, κ 0.17. The user has decided the direction: separate drag and wind. Part B would re-measure the same reading on new seeds and could not change that choice.

Part A runs unchanged. It still checks that the error-split log does not change the flight (X2), because later stages use the same log. The ENV-H numbers stay INCONCLUSIVE and descriptive.
