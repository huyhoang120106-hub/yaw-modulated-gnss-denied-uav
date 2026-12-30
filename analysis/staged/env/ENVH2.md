# ENV-H2 result (Part A only; Part B dropped by the user)

Criteria: `ENVH2_criteria.md` (a3162a5, revision 1 in e362fd1). Raw output: `ENVH2_partA_output.txt`.

32 flights: the E0-flying flights of steady5 and vk05, seeds 92101–92108, one thread, flown with the current code (`envh2a`) and with the ENV-G code of 4e69234 (`envh2b`, no error-split log).

| reading | comparison | result |
|---|---|---|
| **X2** (check) | `envh2a` ≡ `envh2b` | **PASS**: 16 of 16 bit-identical (t, d, e, ev, Pp, divergence time) |
| X1 | `envh2a` vs the ENV-H files (default threads, heavy load) | 16 of 16 bit-identical |
| X3 | `envh2b` per-cell E0 medians vs the committed ENV-G output | mismatch, the same as ENV-H: `envh2b` is bit-identical to ENV-H, so its medians are the ENV-H medians (steady5 T50 214 vs 208, e300 69 vs 77; vk05 e300 510 vs 627) |

## What it means

- **H-c (the error-split log changes the flight) is excluded.** The ENV-G code and the current code give bit-identical flights.
- **H-a (thread / load non-determinism in the rebuilt setup) is excluded.** One thread and the default threads under heavy load give bit-identical flights. The rebuilt setup is deterministic.
- So the ENV-G numbers for these two E0 cells cannot be reproduced on this machine even with the ENV-G code. The difference lies in the arithmetic of the environment the original ENV-G run used, before the container restart (H-b): the Octave / BLAS build, or the CPU. Some E0 flights are chaotic enough late in the branch for last-bit differences to change T50 and e300. kdall's flights and all early E0 values were not affected.
- ENV-H stays INCONCLUSIVE, as fixed. Its descriptive numbers come from deterministic, log-neutral flights. The ENV-G values of these two E0 cells hold only for the old environment.

Part B was not run (user, revision 1).
