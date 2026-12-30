# SC criteria: scouting E1h against IAE-R and VB-AKF before G3f

This is a scouting run, not a gate (user 2026-11-17: "chạy thăm dò trước đi"). It decides whether E1h must be improved before the comparison G3f, and why. Block E (G3f) stays untouched, so G3f stays an honest final comparison.

## Why

In the G3f pilot (2 seeds, light wind, mid vibration):
- IAE-R and VB-AKF were close to E1h at W 20 (73–84 against 99 m) and ahead at W 50 (235–295 against 168 m);
- E1h's velocity error at the loss was about twice theirs (0.37 against 0.19–0.21 m/s);
- E1h's own position std at 60 s was smaller (18 against 43 m).

## Flights (`sc_cells`, `sc_jobs`)

- E1h, IAE-R, IAE-R(s), VB, VB(s); real coloured vibration, mid and high groups; light and moderate wind.
- **Dev block F, seeds 92451–92470** (20 seeds; their purpose, scouting, is written here before use).
- 5 × 4 × 20 = **400 flights** on the user's MATLAB (set `sc`).
- New logging only (no estimator change): the accelerometer R each filter used at the loss (`ram0`) and its gust model (`gust0`). The other logs exist already.

## Output (`sc_summary`) and reading (fixed now)

**Printed** per cell and W:
- the medians of L*;
- E1h/each competitor, paired HL with a 95 % CI, marked "E1h BEHIND" if the CI is below 1 and "E1h ahead" if above;
- diagnostics (medians): the wind error at the loss, |v0|, the R std used, the gust model, the position std at 60 s, the true speed, speed faults.

**Reading:**
- If E1h is BEHIND any competitor in any cell at either W, E1h is improved before G3f: a design stage with its own criteria, on another dev block.
- Otherwise G3f is run as committed.
