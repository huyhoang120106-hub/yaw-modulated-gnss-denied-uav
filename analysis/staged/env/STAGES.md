# Stages of the 2D measured-wind series, one line each (S3 onward; dev data)

Each row is the stage's own fixed verdict. Its report file holds the numbers, the criteria and the reasoning. Stages before S3 (the ENV / G / RC / NM series) are summarised in `analysis/decisions.md` and the git history.

| stage | question | verdict | file |
|---|---|---|---|
| S3 | E2 (wind law in flight) in the real 2D filter | L\* PASS 6/6; honesty FAIL (over-confident in moderate / strong wind) | `S3.md` |
| S3b | E2 v2: the law from the observed wind | PASS; ρ(60) 1.06 / 1.24 / 2.99 | `S3b.md` |
| SD | Farther and safer with the own-bound stop | FAIL (R1 safer 0/6, R2 farther safely 4/6) | `SD.md` |
| OB | How much can better knowledge at the loss buy (oracle bound) | decision A: 1.24–1.95× over the best competitor; post-loss wind dominates | `OB.md` |
| AP | An AI safe-distance predictor | FAIL (no gain at the 95 % guarantee) | `AP.md` |
| LH | Longer corridors (W 100 / 200) | no long-horizon edge over every competitor (E2 v2) | `LH.md` |
| TD | E2 v2's bad tail | state at the loss (W 50) | `TD.md` |
| V3 / V4 | Loss smoothing / re-observation | V3 FAIL; V4 pilot failed, not flown | `V3.md`, `V4_criteria.md` |
| OS | Where the room is: drag or state | DRAG (strong wind) | `OS.md` |
| DC | Why the drag calibration is off | heading held confounds bias and wind; the fit is circular | `DC.md` |
| DM | Mixed drag form | pilot failed; offline tests | `DM_criteria.md` |
| YC | Heading changes + whole-series calibration | drag right (median 0.98–0.99×); phase 1 FAIL in strong wind | `YC.md` |
| YD | Why YC gains little in strong wind | SIG (the claimed drag uncertainty) | `YD.md` |
| KS | The claimed drag uncertainty swept | H-con confirmed; admissible 1–2 %; still rising at 1 % | `KS.md` |
| KS_debug / KC | Root cause of KS's anomaly | gust routing on some segments only (2/8); stale bias general (7/8); full-filter over-confidence needs a truth-model mismatch | `KS_debug.md`, `KC.md` |
| BR | Bias re-initialised at the calibration | criteria, code and pilots done; not flown (waits for the open issues) | `BR_criteria.md` |
| NF | Would Neural-Fly help | no: our physics model ties or beats DAIML on its own real flights | `NF_check.md` |
| AUDIT | Whole-code review | 35 findings fixed; open issues listed | `AUDIT_2026-12-02.md` |
| RN | Every flyer on the fixed base (PX4 drag noise); ours carries no set value | criteria + sweep (revisions 1–2) written; pilot: bias error and over-confidence cut on 4 worst segments; e2c fails on 92757 (calibration 0.65×) | `RN_criteria.md` |
| CF | A calibration that is right, and knows when it is not | criteria, options (multi-start, LS claim, profile likelihood), export and re-fit tools written; waiting for the data (MATLAB) | `CF_criteria.md` |
