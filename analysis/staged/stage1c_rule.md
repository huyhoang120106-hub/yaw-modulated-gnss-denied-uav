# Stage 1c: configurations and selection rule (committed before any stage 1c flight)

F1 is dropped (user, stage 1c). It duplicates the gust state: τ_a 8 s overlaps the E0
gust bandwidth, and its σ was derived from the 7 m/s design wind. It is not re-derived.

## Configurations

All use the baseline truth and setup of stage 1: GNSS on for 600 s, MoTUS v1 days, G1
drift WORST, heading 1°, N2 with the step 0 fix.

| config | E0 | sets |
|---|---|---|
| C0 | the stage 1 E0 (23 states) | A, B |
| C1 | C0 + F2 only: the stage 1b 33-state E0 with the F1 std set to 0, so its two states are inert; 8 scale / cross-axis consider states with prior 0.02/√3 | A, B |
| C2 | C0 + F1 only: the F2 prior std set to 0 | A only, to confirm F1 as the culprit |

Sets: A = 92101–92120, hold-out B = 92121–92140. No v2 test seed is used.

## Checks

- The stage 1 checks **unchanged**: `checks/check_stage1.m`, same thresholds.
- Also reported: tilt NEES/dof (the median over t > 30 s of the seed-mean tilt NEES / 2),
  and the per-seed fixed tilt offset after the sweep, over σ.

## Selection rule

- **E0-std = C0 or C1, whichever has the lower tilt NEES/dof on set A.**
- The ordering on set B is reported as confirmed or not confirmed. The choice follows
  set A either way.
- The chosen E0 is frozen as "E0-std" (`experiments/wpn/wpn_e0_std.m`, git tag `e0-std`),
  with its NEES / NIS recorded as measured. A T1.1 FAIL stands and is reported.

Check script: `checks/check_stage1c.m`.
