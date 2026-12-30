# Stage 0: amendment 3 truth model (gyro drift from take-off)

**Result: PASS (T0.1–T0.4).**

| | |
|---|---|
| criterion | `analysis/criterion_escape_v2.md`, amendment 3 (fd79241) |
| code and check script | 34e04fa, committed before the check ran |
| check script | `checks/check_stage0.m` |
| log | `results/stage0.mat` (not in git) |
| platform | Octave 8.4 |
| seeds | development seeds 92101–92150 only; no v2 test seed (93201–93400), no v2 test day |

**Model:**
- G1, level WORST: a Gauss–Markov gyro bias per axis, with b(0) = 0 at take-off.
- σ∞ = 0.866 °/s and τ = 53 880 s, so that σ(120 s) = 0.0577 °/s.
- It is driven by the flight's own noise sequence, so it does not depend on t_loss.
- The amendment-2 ramp after t_loss is removed.

## Checks

| check | criterion | numbers | result |
|---|---|---|---|
| **T0.1** drift starts at t = 0, independent of t_loss | seed 92101, two t_loss values with the same draw length: identical series; b(0) = 0; b(dt) ≠ 0 | t_loss 457.9 and 539.5 s; 144 000 steps; max \|difference\| **0** rad/s; b(0) = [0 0 0] | **PASS** |
| **T0.2** bias std at 120 s against the analytic value | (a) variance recursion with the implemented coefficients within 5 % of σ∞√(1 − e^(−240/τ)), which must also be within 5 % of the DESIGN target; (b) the analytic value inside the 95 % χ² interval of the RMS over 50 seeds × 3 axes | (a) recursion 0.05774, analytic 0.05774, target 0.05774 °/s (relative −2e−10, 4e−15). (b) RMS over 150 = 0.05551 °/s, 95 % CI [0.04988, 0.06260], −3.8 % from the analytic value | **PASS** |
| **T0.3** drift off and vibration off are bit-identical to the v1 code | v1 `wpn_simulate.m` (b8bedf8) with only the MIL-F-8785C erratum line, against the current code on short test flights (t_loss 60 s, 10 s outage, step 0 fix) | seed 92101 Dryden G1, 92102 MoTUS G1 (2018-12-20), 92103 Dryden G0: all **bit-identical** (res, pre, t_loss) | **PASS** |
| **T0.4** tests and class check | test_wpn, test_wind_mil without error; platform_param_classes no bad entry | test_wpn pass; test_wind_mil pass; 0 bad of 63 entries | **PASS** |

## Notes

1. **E0 random walk.** E0's gyro-bias random walk √(2σ∞²/τ) is 9.209e-5 rad/s/√s.
   - That is 0.11 % above the amendment-2 value of 9.199e-5.
   - Amendment 3 says the two are "equal to three digits"; they are not quite. This note
     corrects that wording.
   - The test tolerance is 2e−3.
2. **T0.2(b) is statistical.** With 150 samples, the RMS has a 95 % interval of about
   ±12 %. The 5 % tolerance applies to (a), the implemented coefficients.
3. **T0.3 isolates only the code path.** The v1 reference uses today's parameter files and
   functions. Since b8bedf8 these differ only by fields added to `wpn_params` and
   `wpn_level` (the v1 code does not read them) and by `wind/mil_low_altitude.m`.
4. **Disclosure.** `tests/test_wpn.m` was run during development, before the check script
   was committed. The run recorded here is the committed script's.
5. **Observed, not changed** (outside amendment 3, which covers the gyro only): the
   accelerometer thermal drift of G1 (ICM-20689 zero-g tempco × dT) still starts at
   t_loss, while E0's accelerometer-bias random walk runs through the whole flight. This is
   the same kind of mismatch that amendment 3 removed for the gyro.

**Stopped after stage 0.**
