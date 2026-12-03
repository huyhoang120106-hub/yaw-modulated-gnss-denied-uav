# DX criteria: where the honest flyer's error comes from on the segments it loses

Written 2026-12-03, before any DX evaluation. The user: "làm đi" (read the logs first, fix the right place after).

## Why (`RQ_criteria.md`, RQ2)

- The honest flyer (e2c + KM) ties the set 1 % (e2k1) on 6 of 8 strong segments, both straight and back.
- It loses badly on 92757 and 92777, already on the straight leg: Lc at W 200 592 vs 914 m and 476 vs 1029 m.
- Question: on those segments, is the error a **wind error the flyer already carries at the loss** (the hand-over
  from the calibration), or a **drift that builds up after the loss** (drag, tilt)?

## Method (no new flight; `experiments/p2/dx_rq.m`)

- Input: the 16 RQ flights (`results/env/rqQ{1..16}_*.mat`), both flyers on all 8 segments.
- The straight leg after the loss (env log, 1 Hz). Window: from the loss to the time T the flyer's error first
  reaches 100 m (W 200).
- Fit per axis on the window: e(t) = e0 + s·t + a·t²/2.
  - The linear share s·T / |e(T)|: a velocity error that is there from the start (a wind error at the loss).
  - The quadratic share a·T²/2 / |e(T)|: a drift that grows after the loss.
- Also: the flyer's wind error at the loss (env.ewl), compared with s; NEES at 60 s.

## Labels (fixed now; on the two losing segments 92757 and 92777, honest flyer)

| label | condition (both losing segments) | reading → next |
|---|---|---|
| **X-hand** | linear share ≥ 0.7, and \|ewl\| ≥ 2 × the set 1 %'s \|ewl\| on the same segment | the error is a wind error at the loss → fix the hand-over (carry the calibration's drag–wind correlation, H-corr) |
| **X-drift** | quadratic share ≥ 0.5 | the error grows after the loss → a diagnosis re-flight with the state log (`dbg_log`) to split drag / tilt / wind |
| unclear | neither | → the same diagnosis re-flight |

The tie segments (92761, 92768) are reported beside them as controls. Logging and fit only; no threshold changed after.
