# Run rec5: what spoils E2 in the first seconds of strong wind (diagnosis; written 2026-12-23, before the run)

Purpose: decide whether an E2 v6 is worth building, and which one. Diagnosis on dev segments: never a result for the paper, no scale, no flyer, no criterion changes. E2 v5 stays E2 until a v6 passes its own gate.

## Why
- The repair proposed in `STRONG_diag.md` (white term of the law fit) is withdrawn: in the one-axis model even the true wind law gives nothing in strong wind (Section "Second pass" there).
- On the East axis, where no compass helps, E2's extra error in strong wind starts at the loss: speed error 0.066 m/s against 0.047 (PX4) half a second after it, 0.110 against 0.064 one second later (197 S7 flights). `e0cm5` (law never applied) does the same.
  So the learned law is not the cause, and the state E2 has at the loss (tilt, accelerometer bias) is suspect. **H: before the loss E2 trusts its drag measurement too much in strong gusts, and that measurement moves the tilt and the accelerometer bias.** PX4 without drag fusion has no such measurement.
- No existing record holds the sensor stream before the loss, so H cannot be tested without new flights.

## Flights
`e2cm5` on 40 of the 139 dev segments (`v5_seeds`), chosen by a rule without looking at any result: in each class the seeds in order, evenly spaced (index floor((i + 0.5) N / n)): 20 strong, 10 moderate, 10 light.
strong 92752 92755 92757 92760 92762 92764 92767 92769 92771 92776 92778 92780 92783 92785 92788 92790 92793 92795 92797 92799 (17 days); moderate 92703 92708 92713 92718 92723 92728 92733 92738 92743 92748;
light 92653 92658 92663 92667 92672 92677 92682 92687 92691 92697. The other 99 dev segments are kept for the gate of a v6, if there is one.
The flights are those of the run `fc`; two recording shadows (`analysis/diag_strong/shadow`) write the 200 Hz sensor stream and the flyer's state from 130-140 s before the entry to 60 s after it. About 20 minutes on GitHub (40 jobs).
Request: mode diag, fn diag_rec5, tag rec5, flyers [e2cm5], nparts 40. Flown only when the user names the run.

## Checks (any FAIL: STOP, no reading)
- **A** 40 of 40 files, entered flights with a record starting 120-145 s before the entry; the position errors at 1 Hz equal those of the same flight in `fc` (within 1e-6 m).
- **B** the replay with nothing changed (`base`) gives the flown position error at the 1 Hz samples within 1e-3 m until the entry and 1e-2 m until 20 s after it (Octave against MATLAB rounding).

## Reading (`rec5_replay.m`, `rec5_eval.py`, fixed now)
Open-loop replay with the variance of the drag measurement (`em.R_acc0`) multiplied before / after the entry: `base`, `preInf_post1`, `pre1_postInf`, `preInf_postInf`, and 4, 16, 64 on both sides.
- **H SUPPORTED** when in strong wind `preInf_post1` lowers the rms growth of the position error over the first 10 s by at least 15 % against `base`, upper end of the 90 % day-block interval of the ratio below 1. Otherwise NOT SUPPORTED.
- NOT SUPPORTED: no v6. E2 v5 goes to S8 as it is, and the paper reports the strong-wind limit.
- SUPPORTED: the sweep shows which weight helps in strong wind without harming light and moderate. A v6 may then be designed with ONE rule for the weight, computed in flight from what E2 already measures (its own noise estimate and the white term of its law fit), no number tuned per wind class;
  the constant-law twin, IAE and VB get the same rule. Its criteria are written before its flights; the gate uses the 99 other dev segments, then S7 again.
- Limits: open loop (the drone flew on v5), one flyer, 40 flights; a sweep on dev data is a design aid, not evidence.

Tools checked before the run: the recorded flight equals the unrecorded one bit for bit, and the replay of a recorded stretch gives the flown state exactly (Octave, seeds 92845 and 92846); `rec5_eval.py --selftest`.

## Note after the run, before any reading (2026-12-23)
Check B is computed at the flight's own log steps inside the replay tool (`<out>.chk`). A first comparison interpolated the 0.5 s output to the log steps and differed by up to 0.5 m: the position error is not smooth on that scale (the drag updates move the position directly), so the interpolation was wrong, not the replay.
Three flights replayed at the exact steps agree with the flown error to the last printed digit (1e-6 m). Reading rule, variants and thresholds unchanged.
