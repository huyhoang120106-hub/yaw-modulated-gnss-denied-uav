# SD rank check: does a flyer's own bound pick out its risky flights? (gate for option A)

Written 2026-11-30, before it is run. The user asked me to decide ("là m định lmj"); I chose option A of `SD.md`, whose first step is this check.

**Hypothesis He (from `SD.md`, Ha).** In the first ~10 s after the entry, VB and IAE's own bound follows each flight's true error better than E2 v2's: they reach ≤ 5 % danger with a smaller bound.

**The check (`sd_rank`, `env_matlab_run('sdrank')`; no flights).** Per flyer and class, the Spearman rank correlation, across the 50 segments, between the own 95 % bound and the true error |e| at 10 s and 30 s after the entry.

**Rule (fixed now):**
- **A goes on** if the best of IAE-R, IAE-R(s), VB, VB(s) exceeds E2 v2 by ≥ 0.10 at 10 s in ≥ 2 of the 3 classes.
  - Next: criteria for the fix, where the uncertainty at the loss comes from each flight's own data.
  - Then 150 flights on S3's segments.
- **Otherwise A is dropped**, before any flight. The early gap is then not the bound's ranking, and I report the alternatives.

The 30 s values and the other flyers are logged.
