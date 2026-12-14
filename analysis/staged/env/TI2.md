# TI-2 result: drag-scale-free gust intensity, two-axis, all cases at once

- Criteria: `TI2_criteria.md`, committed before any flight (ba38f89), with two revisions:
  - revision 1 (77b10a6), during the flights;
  - revision 2 (2768b82), after the flights and before any number was printed.
- Output: `TI2_summary_output.txt`.
- Run: 336 flights, E0 flying, dev seeds 92109–92116, GNU Octave 8.4. The container restarted once during the run; the 78 files written before the restart were each loaded and checked, then the run resumed.
- No file is missing and no flight diverged. 38 flights were infeasible for the mission (strong wind).

## Decision: **NOT FEASIBLE** (by the rule fixed before the run)

| set | cells | PASS | FAIL | NOT MEASURABLE | NOT FLOWN |
|---|---|---|---|---|---|
| core | 30 | 22 | 5 | 1 | 2 |
| robust | 12 | 10 | 0 | 0 | 2 |

The core FAILs are all **cells without turbulence**:

| cell | s_hat | s_true | \|err\| | rule |
|---|---|---|---|---|
| calm, 8 m/s | 0.111 | 0 | 0.111 | ≤ 0.1 |
| steady 2, 8 m/s | 0.131 | 0 | 0.131 | ≤ 0.1 |
| steady 5, 3 m/s | 0.121 | 0 | 0.121 | ≤ 0.1 |
| steady 5, 5 m/s | 0.132 | 0 | 0.132 | ≤ 0.1 |
| steady 5, 8 m/s | 0.152 | 0 | 0.152 | ≤ 0.1 |

In these cells the statistic reads a false gust intensity of 0.11–0.15 m/s where there is none. The floor grows with the path speed and with the mean wind:
- calm: 0.046 → 0.054 → 0.111 m/s;
- steady 5: 0.12 → 0.15 m/s.

The ratio column of these cells is meaningless: it divides by an s_true of about 1e-16. The absolute rule applies there.

## Every turbulent cell passes

Median s_hat / s_true:

| wind | 3 m/s | 5 m/s | 8 m/s | TI-1 one-axis (same flights) |
|---|---|---|---|---|
| Dryden 0.2 | 0.82 | 0.81 | 0.94 | 1.54–1.56 |
| Dryden 0.5 | 0.86 | 0.83 | 0.84 | 1.05–1.11 |
| Dryden 1.0 | 0.88 | 0.90 | 0.91 | 0.88–1.00 |
| von Kármán 0.5 | 0.82 | 0.83 | 0.88 | 1.01–1.17 |
| light (MoTUS) | 0.98 | 1.00 | 1.01 | 1.04–1.07 |
| moderate (WFIP2) | NOT MEASURABLE (4/8 abstained) | 1.03 | 1.04 | 0.64–0.71 |
| strong (WFIP2) | 0.95 (3 flown) | NOT FLOWN | NOT FLOWN | 0.54 |

Robust (5 m/s):
- **sh08**, a truth drag law that differs from the filter's: 0.81–0.90, PASS in all 5 flown cells. TI-1's one-axis statistic reads 0.54–0.77 on the same flights.
- **vib1: not tested.** See below.

Against TI-1, the two-axis statistic fixes:
- the crosswind case: moderate 0.69 → 1.03;
- strong wind: 0.54 → 0.95;
- the drag-law mismatch (sh08).

On synthetic Dryden and von Kármán turbulence it reads about 10–18 % low, which is inside the ±30 % band.

## Finding: the vib1 cells did not test vibration

The vib1 flights are **bit-identical** to the base flights. For example, dry05 at 5 m/s, seed 92109: the maximum difference over the whole 19 × 25648 log is 0.

The cause is in the code. `env_run` sets `opt.vib = 1`, but `wpn_simulate` reads `opt.vib` as an index into `n.vib.acc_rms_range = [0 15 30]`, and entry 1 is 0, which is off. The `env_run` comment says "first non-zero level", but that would be index 2.

So the 5 vib1 PASSes say nothing about vibration. **Robustness to motor vibration is untested.** Following the rule (FAIL: no fix, no re-run), it is not fixed here. The fix is to use index 2.

## Scope of the method (where it can and cannot be used)

- **Usable:** horizontal gust intensity from about 0.17 m/s (Dryden 0.2) up to the strong WFIP2 wind, at path speeds of 3–8 m/s. That holds for synthetic and measured wind, head, tail and crosswind, and a truth drag law different from the filter's. The drag scale is not needed.
- **Not usable:**
  - **It cannot tell "no turbulence" from about 0.15 m/s of turbulence.** It reads a false floor of 0.11–0.15 m/s at higher path speed or in steady wind.
  - **Slow flight in moderate wind:** at 3 m/s it abstains in half the flights. This happens when the tailwind is about equal to the path speed, leaving too little air flow along body x.
- **No reading:** strong wind at 5 and 8 m/s, where the mission itself is infeasible.
- **Untested:** motor vibration (the vib1 bug above).

## Cause hypotheses for the FAILs (not tested; nothing fixed)

**H1. Noise in the ground velocity.** g' = v_g' − v'. Here v_g is E0's GNSS-aided ground velocity, which carries GNSS velocity noise and the filter's correction jumps. The noise subtraction (var(diff f)/2) covers only the accelerometer; nothing removes the noise in v_g. A ~0.1 m/s fluctuation in v_g would give the observed floor directly.

**H2. Incomplete removal of the vehicle's own motion.** The vehicle's own velocity fluctuation cancels between v_g' and v' only if the drag matrix M is exact:
- m_y is taken from CB's anisotropy, but the truth's per-axis drag differs by up to ±15 %;
- the drag is linearised.

The leftover share of the vehicle's own motion reads as gust. That motion is larger at higher airspeed, where the controller works harder against drag. This matches the floor growing with path speed and mean wind (steady 5 > steady 2 > calm).

**H3. Coloured noise.** var(diff f)/2 removes only white noise. Slow parts, such as the bias estimate moving inside the window or the response of the closed loop, stay in var f'.

A check that separates H1–H3 needs no new flights: on the existing calm and steady5 logs, split var g' into the parts from v_g' and from v'. That diagnosis, and the next step, go to the user.

## Limits

- 8 seeds per cell: a pilot, with no CI.
- Octave only, so the random draws differ from MATLAB.
- The truth wind enters only s_true. The statistic itself uses estimator quantities only.

## Addendum: user scope decision (2026-11-13, after this result; `analysis/decisions.md`)

The user left the no-turbulence winds (calm, steady 2, steady 5) out of the scope, because in flight there is always some turbulence. The verdict above, under the committed criteria, stays **NOT FEASIBLE**.

Re-read under the user's scope (`ti2_summary([], {'calm','steady2','steady5'})`, `TI2_scope_output.txt`; same flights, same thresholds):
- core: 21 cells; PASS 18, FAIL 0, NOT MEASURABLE 1 (moderate at 3 m/s), NOT FLOWN 2 → **FEASIBLE**;
- robust: 10 PASS, 0 FAIL. The code prints "FEASIBLE and ROBUST", but that holds for the drag law (sh08) only: vibration is untested (vib1 bug above).
