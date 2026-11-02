# Stage A1e report: the linear filter (d) in the loop — **PASS**

Criteria: `analysis/staged/A1e_criteria.md`; code and check script committed before the run
(47a3614; T10 unit test passes). P2 dev seeds 92101–92150, S0 branch, v = 5 m/s. 100 runs,
0 failures, 0 non-finite. Baseline: E0-std in the loop on the same seeds (A1d runs).

## T11 (paired, Wilcoxon signed-rank on log L*_lin / L*_E0)

| class | W | in-loop linear | E0-std | shadow (A1d) | median ratio | HL [95 % CI] | p | |
|---|---|---|---|---|---|---|---|---|
| light | 20 | 91 m | 73 m | 80 m | **1.32** | 1.28 [1.15, 1.43] | 8e-5 | PASS |
| light | 50 | 167 m | 117 m | 140 m | **1.54** | 1.46 [1.25, 1.68] | 8e-6 | PASS |
| moderate | 20 | 93 m | 65 m | 83 m | **1.44** | 1.42 [1.25, 1.63] | 2e-6 | PASS |
| moderate | 50 | 165 m | 103 m | 141 m | **1.52** | 1.45 [1.29, 1.66] | 2e-6 | PASS |

**A1e: PASS** (all four cells, every seed differs: nonzero 46–50).

## Findings

1. **The bound-matched linear filter in the loop extends the safe distance by 32–54 %
   (HL 28–46 %) over E0-std**, in light and moderate wind, both corridors.
2. In the loop it does better than as a shadow (91–167 vs 80–141 m): when the controller
   tracks the better estimate, the vehicle flies closer to the path, so the drag operating point
   stays nearer the linearisation.
3. Against the bound (moderate): in-loop 93 m vs B_E0 94 m at W 20 (**0.99 of the PCRB**),
   165 vs 208 m at W 50 (0.79). Against the A1c filter-(d) value: 1.04 and 0.88 (that value is
   the linear-world prediction of this filter, not a strict bound; the closed loop can exceed it).

## Caveats

- Dev seeds (the criteria and the filter were designed and checked on them). The claim needs
  the **test seeds 95001–95200 on the test days** with the code frozen (P2 criteria Section 1).
- The filter is linear about the path and E0's wind at 60 s; long flights with a large wind
  change or manoeuvres would need re-linearisation (an EKF form of the same model).
- Heading and drag scale still come from E0.

## Proposed next step (needs your OK)

Freeze the code at this commit and run the **test** (seeds 95001–95200, MoTUS test days of
069bf6c, WFIP2 moderate test days of `data/wfip2_days.csv`), E0-std and the in-loop filter,
S0 branch: 2 estimators × 2 classes × 200 seeds ≈ 800 runs ≈ **7–8 h** on 4 cores.

## Correction (2026-11-02, stage B1)

The A1e linear filter used the **truth** drag coefficient while E0-std used its ±15 % mismatched
one (`decisions.md`, defect entry), so the gains above were optimistic in principle. Stage B1
re-ran this setting with E0's drag model in the linear filter (`B1.md`, cell B1a): 89 / 172 m
(light) and 92 / 163 m (moderate) vs E0 73 / 117 and 65 / 103 m, ratios 1.32–1.53, all
p ≤ 1e-4. The A1e numbers are essentially unchanged; robustness to other mismatches is in `B1.md`.
