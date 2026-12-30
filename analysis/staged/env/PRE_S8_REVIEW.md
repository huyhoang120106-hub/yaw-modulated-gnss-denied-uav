# Review before S8 (user 2026-12-22: "cần 1 đội để phản biện ngay"), result debate
Four independent read-only reviewers: journal critic, statistics, code and fairness, literature. The director checked the citations marked (c) in the repository. No flight, no test-day data.

## Verdict: do NOT fly S8 yet
As it stands the critic would reject; "major revision" once items 1-3 are answered. S8 would probably say WIN (the statistician's estimate 0.94, a judgement), but it would not show that the learned wind law is the reason.

## Must be settled before S8
1. **(c) No rival has a sensible constant wind law. Found by three reviewers independently.**
   - `e0cm5`, every IAE and every VB fly sigma about 1.5 m/s, T about 16 s, q = 0.01 (all from ASSUMPTION values; `params_default.m:68, 261`, `e3_model.m:13-20`). E2's learned medians on S7: sigma 0.65, T 7.2, q 0.034.
   - The user decided on 2026-12-04 that the rivals fly q 0.01 AND 0.05 (`decisions.md:690-700`). In 2D the best rival was always a q 0.05 variant and all five tied E2 at W 20 (0.97-1.02, `RN.md`); the best constant (q x 10)
     was level with or slightly above E2 (0.87-0.99, `S3.md`). **The 3D port dropped these flyers (`S5_criteria.md:34-35`) and nothing records a decision or told the user.** Bug L32.
   - So the 3D leads (1.21 over IAE / VB, 1.13 for the law) may shrink. By how much is unknown: no such 3D flight exists. In fairness, in 2D the law still beat `e0cmq5` by 1.09.
2. **(c) S8 tests the package, not the novelty.** The calibration path differs: E2 flies a 60 m figure-eight with heading changes, all loops, and may fit a mixed drag form; IAE, VB, PX4 fly 10 m, heading held, last loop, forms L or Q.
   Everything except the law is worth 1.07 at W 20 (`S7c.md`). "Same base and sensors" was incomplete. The law must become a gated hypothesis: E2 against its own twin with the best constant law.
3. **(c) The S8 judge has no completeness gate.** A missing flight counts as lost: deleting 75 `iaer1005` rows still gives WIN and moves R from 1.21 to 1.39. Bug L33. Also not built: `s5_check` tag `s8`, seeds `s8` in `sim.yml`,
   the per-source / NEES / shrinkage tables promised in `S78_criteria.md` Section 6; Sections 2 and 9 still say 10 flyers.
4. **Goodall-type tuner** (replayed practice outages): decided for 3D (`decisions.md:709-714`), never built, no record of dropping it. Build it, or drop it in writing. The literature reviewer accepts discussion only if item 1 is flown.
5. **(c) PX4 reads the raw magnetometer** (soft iron, motor current), the others a heading with 1 deg white noise. Effect on 1.283 unknown.
6. **Tolerances have no source.** Commit an advantage-versus-tolerance curve (+-5 to +-25 m) before S8.

## Wording (no flight needed)
- The judged pass is a planned re-entry after the return and the calibration, not the first sudden loss.
- Not new: learning Q before an outage, wind parameters from lagged statistics, wind states in model-aided navigation, a covariance-based safe time. Not supported: "knows better when to stop".
- Defensible novelty (moderate): *to our knowledge, no published work identifies, in flight and from the navigation filter's own wind estimates on a multirotor without airspeed sensor or camera, the gust intensity, correlation time
  and mean-wind random walk, and then uses them as that filter's process model after a GNSS loss.*
- New close works: Rhudy 2019 (10.2514/1.i010652, title only read), Yoon et al. 2019 (10.1016/j.ifacol.2019.11.280), Zhao, Fang, Li 2015 (10.1017/S0373463314000599), Mueller et al. 2016 (10.33012/2016.13466). Titles checked on Crossref.
- P2 passes with probability 0.70 even at a true 5 % loss rate: say "passed the pre-set band", give the exact interval.

## Supported
- Independent recomputation of S7 matches (1.208 / 1.210 / 1.283 / 1.130 at W 20). E2 leads `iaer1005` on 101 of 103 days and in every source and class. Day split-halves: median 1.21, 5th percentile 1.15.
- No path by which a real flyer receives truth. One code path for stop, error and bound. Flights that reach the log end and count as safe: 0 on S7 for the five main flyers (criteria text and code differ there; no effect).
- S8 is still blind. E2's bound ranks flights better than the other filters' bounds (Spearman 0.64 against 0.33-0.34; the critic's figure, not recomputed).

## Proposal (needs the user)
**Fair-comparison dev run `fc`** on the 139 dev segments, criteria committed first; it can only strengthen the rivals:
- q 0.05 on `e0cm5`, `iaer1005`, `vb5` (the 2026-12-04 decision);
- one constant law (sigma, T, q) fixed from S7 on the same three;
- `iaer1005` with E2's calibration path; `e0p_def` with a heading as clean as the others'.
Then S7 for the rivals that matter, new frozen scales, the S8 gate, and only then S8. If E2 only ties the best constant law, the claim changes to: *as good as the best offline-tuned constant, with nothing tuned beforehand*.

Decision input: **Refine**.
