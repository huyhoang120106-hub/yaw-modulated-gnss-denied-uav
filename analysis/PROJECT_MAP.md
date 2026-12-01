# PROJECT MAP: read this first (updated 2026-12-01, YD: SIG)

A one-page map of the project. **Read this before anything else.** Then read only the files the current task needs.
- Governing plan: `analysis/PLAN_v5.md`. Rules: `CLAUDE.md`. Closed decisions: `analysis/decisions.md` (long; search it, do not read it whole).
- Keep this map current: the `project-map` skill says when and how.
- **Research kit (`rk-*` skills, source in `research-kit/`):**
  - lessons in `analysis/LESSONS.jsonl`; recall at the start of each stage with `python3 .claude/skills/rk-lessons/scripts/lessons.py top analysis/LESSONS.jsonl`;
  - every reported number checked with `.claude/skills/rk-verify/scripts/verify_numbers.py`;
  - every citation checked with `verify_citations.py`.

## 1. The research in five lines

**Scope (advisor + user, 2026-11-30):** empty area, no camera, random wind, straight flight; how long do other algorithms last after the GPS loss; ours tracks as well as possible. **Criteria: farther, and safer.**


1. A quadrotor (SK8, Pixhawk 4 sensors, no camera, no airspeed sensor) loses GNSS without warning in gusty wind and must dead-reckon with IMU + drag model.
2. **The root:** after the loss the wind cannot be predicted. Every filter's error comes mostly from the wind's change, and every filter in use (PX4, IAE, VB, our E1h) sets the mean wind's random walk about **10× too small**. So they are overconfident (OC: 2–20×) and fly shorter (RC).
3. **Our algorithm E2:** the EKF **identifies the law by which today's wind changes** (gust σ, T; mean-wind random walk q) from its own wind estimates in flight (structure function, lags 1–300 s), and flies on with it after the loss. One mechanism, no assembled blocks.
4. **Main contribution C1 (to build):** a wind-class map + a safety map on top of an honest filter. The drone knows how far it can go after the loss and goes farther at the same safety than the competitors with their own maps.
5. **Official numbers come from 3D 6-DoF** on hundreds of measured wind segments, all flyers frozen, one run.

## 2. Where we are

```mermaid
flowchart LR
  OC[OC: filters overconfident<br/>PASS]:::done --> WS[WS: wind not predictable,<br/>spread learnable<br/>CONFIRMED*]:::done
  WS --> RC[RC: q x10 beats competitors<br/>8/12 - ROOM]:::done
  RC --> S3[S3: E2 in the real 2D filter<br/>FAIL: L* PASS 6/6, honesty 1/3]:::done
  S3 --> S3D[s3d: E2 + drift correction<br/>to run]:::todo
  WS --> WSC[WSC: a smoothed estimate<br/>hides wind variance]:::done
  WSC --> S3B[S3b: E2 v2, law from the<br/>observed wind: PASS]:::done
  S3 --> S3B
  S3 --> SD[SD: farther + safer<br/>FAIL: R1 0/6, R2 4/6]:::done
  S3B --> SD
  SD --> S4[S4: wind-class + safety<br/>maps in 2D]:::todo
  S4 --> S5[S5: 3D port<br/>11-14 days]:::todo
  S5 --> S6[S6: 3D pilot, run time]:::todo
  S6 --> S7[S7: 3D calibration, freeze]:::todo
  S7 --> S8[S8: the one 3D test run]:::todo
  S8 --> S9[S9: paper]:::todo
  classDef done fill:#cfe8cf,stroke:#3a7a3a;
  classDef run fill:#fff1b8,stroke:#a07800;
  classDef todo fill:#eeeeee,stroke:#888888;
```

\*WS holds conditionally on the stand-in estimate; S3 is the decisive check.

**Direction (user, 2026-12-01): long range.** Primary W 100 / 200 m vs every competitor; W 20 / 50 secondary, reported (`decisions.md`).

**KS (2026-12-02): H-con CONFIRMED** (`staged/env/KS.md`). Claim 1 %: fair 1.53 / 1.82× every competitor at W 100 / 200, own bound 1.85 / 2.17×, own danger 8.7–10.4 % vs 36–86 %; TURN still rising at 1 % -> KS2 below 1 % + O-drag diagnostic of an anomaly (rho rises with the claim). Per-flight AI choice ceiling only +6 %.

**Next action (2026-12-01):** YD verdict SIG (`staged/env/YD.md`). The drag scale's *claimed* uncertainty, not its real error, limits strong wind: with a 2 % claim (e2cf) E2 YC equals the truth-drag oracle and beats every competitor at W 100 / 200 (fair 1.16 / 1.43, own bound 1.78 / 2.03, danger 13.9 % vs 36–86 %). The 2 % is unsourced and chosen after the fact: next, a pre-registered sweep of the consider variance (H-con), value chosen on calibration seeds. Neural-Fly: DAIML ties our physics drag at light wind and loses in strong / gusty wind (`NF_check.md` §6).

**Earlier next actions:**
1. Direction (user, 2026-11-30): benchmark → oracle-based performance bound → safety-distance prediction (S4). Autopilot-timeout comparison dropped.
2. **OB done: decision A** (`OB.md`): perfect knowledge at the loss buys 1.24–1.95x over the best competitor (no point >= 2); E2 v2 is within 1.04–1.38 of it; the post-loss wind multiplies L* by >= 4.2–5.4 when known. Bound direction confirmed.
3. **AP done: FAIL by its rule** (`AP.md`): the learned predictor adds +9–12 % for E2 v2 (R-help needs 1.15) and E2 v2 + AI is below the best competitor (0.87–0.96). E2 v2 has the best median L* (85 / 152 m vs VB(s) 73 / 120) but a lower 5 % quantile (41 / 70 vs 46 / 82): the guarantee is set by the worst flights. Hypotheses H1–H3 in `AP.md`; the user decides.
4. Then, by OB's and AP's decisions: S4 criteria (E_cal, coverage, over-optimism rate already fixed in OB_criteria.md), or re-examine the estimator.
5. Speed pilot (`SPD_pilot.md`): faster helps every flyer; not ours.

**Also pending:**
- Re-check every Chen & Bai (CB) value in `config/params_default.m` against the paper's PDF. The user is to attach it; it has not arrived yet.
- References: `refs/references.bib` has 52 entries, all checked (`refs/CITATION_CHECK.txt`; audit in `analysis/staged/env/AUDIT_2026-11-29.md`).

**Do not:**
- ask the user to `git pull` while a MATLAB run is going;
- touch test segments or test seeds (93201–93800) before S8.

## 3. Key numbers (dev data; each traced to its report)

| what | number | source |
|---|---|---|
| Competitors' overconfidence at 60 s after the loss | ρ 2–20 (moderate wind worst). NM truth: measured light wind, but **Dryden** moderate wind; on measured moderate wind it is likely larger (WS_extra); S3 measures it | `staged/env/OC.md` |
| Prediction gain of any wind forecaster over a single-scale model | 1–5 %; AR/ARIMA worse than E2's law | `WS.md`, `WS_extra.md` |
| Single-scale model, Dryden vs real wind (ρ at 120 s) | 0.74 vs 1.70; at 300 s 4× worse on real | `WS_extra.md` |
| E1h with q ×10 vs E1h (half B) | ×1.21, 11/12 points | `RC.md` |
| E1h with q ×10 vs best competitor | above in 8/12 (+17–55 %), level 3, borderline 1 | `RC.md` |
| S3: E2 / best competitor, L\* | 1.03–1.26 (6/6 ≥ 0.90); honesty G1 1/3 | `staged/env/S3.md` |
| S3: E2's in-flight q | 0.079–0.097 m/s/√s (nominal 0.01) | `S3.md` |
| **SD** (own-bound stop): E2 v2 danger | 6–30 % (VB 0–42 %); safe distance / best competitor 0.96–1.24; at equal danger 5 % ahead in 1/6 | `staged/env/SD.md` |
| Own bound ranks risky flights (Spearman, 10 / 30 s) | E2 v2 0.20–0.31 / 0.24–0.50; best competitor 0.08–0.21 / 0.09–0.26 | `SD.md` |
| Autopilot defaults on our E0 filter | 30 s: danger 86–100 %; 5 s: 9–39 % for 17–35 m | `SD.md` |
| **S3b: E2 v2** ρ(60) light / moderate / strong | 1.06 / 1.24 / 2.99; L\* / best competitor 1.10–1.47 (CI > 1 in 5/6); / E1h q ×10 level (0.94–1.06) | `staged/env/S3b.md` |
| L\* ceiling over the best competitor (perfect knowledge at the loss, older design) | 1.28–1.83× | `decisions.md` (CE) |
| 2D MATLAB speed | about 66 NM flights per hour (8 workers) | RC run |
| 3D cost estimate | S3-size run 35–90 h; official run 140–360 h | `S5_port_plan_draft.md` |

## 4. Flyers (bank member names)

| name | what | role |
|---|---|---|
| `e2` | EKF + accelerometer noise awareness + shared drag calibration + in-flight wind law (from its own estimate) | ours until S3b |
| `e2o` | **E2 v2**: e2 with the law fitted on the observed wind (GNSS velocity − drag-model air velocity), `estimator/e2_air_velocity.m` | **ours** (S3b PASS) |
| `e2d` | e2 + E1hd's rehearsal drift correction | comparison (s3d) |
| `e1hqw10` | E1h with mean-wind random walk ×10 | RC's best constant (reference) |
| `e1h`, `e1hd`, `e1hdc` | earlier assembled design (gust fit, rehearsals, drift correction) | ablations |
| `e0p` | E0-std + drag calibration (PX4-style) | competitor / base |
| `iaer`, `iaert`, `vb`, `vbt` | IAE-R / IAE-R(s) / VB / VB(s) | competitors |

## 5. Data

- **Wind bank (dev):** `results/wd/` (random non-overlapping 1600 s segments, 3 components, 20 Hz; `segments.csv` + per-day `.mat`). Not in git.
  - `results/wd_grid_v1/`: the first fixed-grid build, which WS used.
  - Cutter: `experiments/wd/wd_segments.py`.
- **Sources:**
  - WFIP2 z21 21 m (complex terrain; Wind Data Hub account in the environment);
  - ASIT offshore (Zenodo 12802958; one direction per 20-min file, a limitation);
  - MoTUS 27 m (urban, light only; no vertical component in the current CSVs).
- **Splits (rule R4, statistics only):** `data/wfip2_days.csv` (shared by all WFIP2 stations), `data/asit_days.csv`, `data/motus_days.csv`.
- **S3 set:** `data/s3_segments.csv` + `data/s3_wind.mat` (150 flyable dev segments, 50 per class; in git).
- **Seeds:**
  - dev blocks 92xxx (I: 92601–92650 NM / RC; J: 92651–92800 S3);
  - 92900–92905 WS-extra RNG only;
  - calibration 94001–94600;
  - **test 93201–93800, only at S8**.

## 6. Code map

| piece | file |
|---|---|
| 2D simulator (missions, bank members, logging) | `experiments/wpn/wpn_simulate.m` (huge; grep, do not read whole) |
| E2's wind law | `estimator/e2_wind_law.m`; hook in `estimator/e1g_post.m` (`e2` branch); parameters `experiments/p2/e1g_params.m` (`e.e2_*`) |
| Runner / cells / jobs | `experiments/p2/env_run.m`, `*_cells.m`, `*_jobs.m`; dispatcher `env_matlab_run.m` |
| Summaries | `nm_summary.m`, `oc_summary.m` (`oc_nees.m`), `rc_summary.m`, `s3_summary.m` |
| Wind-only checks | `experiments/wd/ws_check.py`, `ws_corrected.py`, `ws_ar_dryden.py` |
| 3D simulator | `experiments/p3d/`, `estimator/e3_*` (port plan: `analysis/staged/env/S5_port_plan_draft.md`) |
| MATLAB commands for the user | `analysis/staged/env/RUN_MATLAB.md` (sections 35–38: OC, RC, S3, s3d) |

## 7. Rules that bite most often

- **Criteria and script committed before any run.** Revisions after a pilot are disclosed; thresholds are never loosened after a result. On FAIL: hypotheses only, and the user decides.
- **The estimator never reads truth.** Results are not committed. Before a commit: `git checkout -- experiments/p1/__pycache__` (or run Python with `PYTHONDONTWRITEBYTECODE=1`).
- **Tests are script-based and Octave-compatible.** MATLAB R2022b only; no Aerospace Blockset and no unapproved toolbox.
- **No model id in commits.** Commits carry the session trailer. The branch is `claude/modest-euler-f9qmgh`.
- **Talk to the user in simple Vietnamese.** Lead with the answer; no raw jargon.
- **Novelty boundary.** Do not sell E2 as "learning Q from simulated outages": Goodall's 2009 thesis did that (`LIT_E2.md`). Ours is the in-flight identification of the wind process.

## 8. Open decisions and risks

- **The safety layer** needs a competitor baseline: ArduPilot's dead-reckoning failsafe (fixed timeout) is the obvious one.
- **3D:**
  - read segments 1:1 in time;
  - MoTUS has no vertical wind;
  - the vibration library has no z axis;
  - IAE/VB and the barometer;
  - **run time is the main risk.**
- **S3 FAILED on honesty** (E2 overconfident in moderate/strong wind, ρ pooled 1.78 / 2.30; `S3.md`); S3b tests E2 v2 on the same segments.
- **Dropped:** yaw excitation, retrodiction, the pre-loss figure-eight, and the return-manoeuvre comparison.
