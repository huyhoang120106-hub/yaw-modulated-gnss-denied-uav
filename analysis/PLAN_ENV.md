> **Superseded on 2026-11-28 by `analysis/PLAN_v5.md` (the user: "bỏ hết plan đi, viết lại plan mới"). Kept as history only; it governs nothing.**

# PLAN_ENV (2026-11-05): safe GNSS-denied flight distance of a drag-aided multirotor

This is the governing plan after the advisor's direction of 2026-11-05. It updates `PLAN_v3.md` and
`PLAN_ERR.md`:
- the return–recalibrate–re-enter loop (C) is **dropped** as the main line;
- yaw modulation and the NN become ablations / negative results;
- the paper is the A side, made into a statistical envelope study, plus a comparison with
  published algorithms.

**Nothing outside this plan is started without the user's OK.**

## 1. The paper in one sentence

> How far can a multirotor fly in a straight line after a complete GNSS loss, as a function of wind
> (measured and model), model uncertainty and speed? Which estimator keeps it within a safe error
> the longest? Our drag-robust EKF is compared against the published drag-aided estimators.

## 2. Contributions (what is claimed, and only this)

1. **Safe-distance envelope.**
   - Horizontal deviation against the distance flown after a total GNSS loss.
   - Safe distance D_ε (the first distance where the deviation exceeds ε) per condition.
   - Conditions: measured light / moderate / strong wind (MoTUS, WFIP2) and Dryden / von Kármán,
     × drag-model error × IMU calibration × speed.
   - Reported with the PCRB bound (A1b / B3) as the attainable limit.
2. **Drag-robust EKF ("ours" = E0-kd):** E0-std with the drag scale released at the loss.
   - It is compared with the classical estimators (Section 4) on identical sensor data.
   - Expected position: about equal to the PX4-style drag EKF with an accurate drag model, and
     clearly better when the drag model is wrong (E3: 1.3–2.0 ×).
   - The claim is **robustness to drag-model error**, not "best everywhere".
3. **Ablations and limits, with mechanism:**
   - a finite yaw manoeuvre after the loss (90° turn, one ±180° period) as a factor: the help / hurt map; continuous sweeping is cited from R0–C3 as the limit result;
   - learning: the WP-N misuse fails; the hybrid drag-residual NN is tested where physics is wrong;
   - fixed conservative drag (C2: explains most of E0-kd's gain);
   - no take-off calibration.

## 3. Fixed experimental design (decided now, not changed after results)

| item | decision |
|---|---|
| Trajectory | Straight line at constant commanded speed, after a cruise phase with GNSS (take-off calibration as E0-std). GNSS is lost completely at t_loss ~ U[120, 600] s and never returns. No turn-back. |
| Stop | Horizontal deviation > 1000 m, or 600 s after the loss (NUMERIC). |
| Evaluation mode | **Primary: open loop on shared data.** The truth flies the path with a truth-state controller; every estimator runs on the **same** IMU / magnetometer / baro stream. This is the standard way to compare navigation filters (identical data), and gives one flight per condition for all algorithms. **Secondary: closed-loop spot check** (the controller on E0-kd), on the base case only, to confirm that the ranking holds. |
| Metrics | Deviation e(d) = \|p̂ − p\| against the distance d flown since the loss: median, P90, P95 curves. **D_ε** for ε = 5, 10, 25, 50 m. Paired ratios between algorithms per seed (Wilcoxon + HL CI, as in all stages). |
| Speeds | 2, 5, 8, 10 m/s. |
| Wind (main grid) | Calm; steady 2 and 5 m/s; Dryden σ_u 0.2 / 0.5 / 1.0; von Kármán σ_u 0.5; measured: MoTUS light, WFIP2 moderate, WFIP2 strong (calibration/dev days only until the test stage). |
| Model error (one at a time around the base) | Estimator drag ± 15 %, ± 30 %; truth linear-drag share 0.8 (the PX4 finding, B2a); no take-off calibration; thermal ΔT 5 °C. |
| Base condition | 5 m/s, MoTUS light, CB drag with ± 15 % per-axis draw, take-off calibration on, ΔT 2 °C. |
| Platform | SK8 + Pixhawk 4 (consolidated, 'WORST'), 2D simulator; 6-DoF (B3) spot check in ENV3. |

## 4. Algorithms (all on the same data)

| id | algorithm | source / why |
|---|---|---|
| A0 | INS only (no drag aiding) | dead-reckoning floor |
| A1 | drag-aided EKF, fixed drag coefficient, wind states | PX4 EKF2-style drag fusion; = E0-std (frozen 87b4e69). The industrial baseline. |
| A2 | linear-drag velocity estimator | Leishman et al. 2014 (IEEE CSM); Abeywardena et al. 2013 (IEEE RAM). The linear filter of B1g, configured as in those papers (citations to be checked against the PDFs before use). |
| A3 | hold-last-wind dead reckoning | the simple operational baseline |
| **Ours** | E0-kd (drag scale released at the loss) | C1 / C2 / E3 |
| Abl-1 | E0-cons (D2 × 1.5, fixed) | mechanism of ours (C2) |
| Abl-2 | **WP-N NN, as specified there** (learned wind fused into E0) | the misuse example: it fails (WP-N). Reported to show why the hybrid below is designed as it is. |
| **Ours + NN** | **hybrid physics + learned drag residual inside E0-kd's measurement model** | Design (fixes the three WP-N causes):<br>- labels come from the GNSS phase only (measured specific force − CB drag at the GNSS-derived air velocity);<br>- inputs are the body-frame air velocity and thrust, with no estimated tilt;<br>- the network adds to the physical drag term in the update;<br>- no learned wind is fused as a measurement.<br>Trained on calibration-seed flights; evaluated on dev / held-out / test. Expected to matter only where the drag-law *shape* is wrong (truth share 0.8). |
| Abl-3 | a published learned-inertial-odometry method | only if it can be reproduced faithfully on our sensor set (decided in ENV0, with the paper checked) |

**Yaw as a design factor (not an algorithm): finite, physically realistic manoeuvres only.**
- Continuous yaw sweeping through the whole outage is not operationally realistic: energy, payload /
  camera heading, and altitude coupling in 6-DoF (B3a). It is not used in ENV.
- Every condition is flown with each yaw factor, and all algorithms run on each flight:

  | factor | manoeuvre |
  |---|---|
  | Y0 | heading held |
  | Y1 | one 90° heading change right after loss detection, then held |
  | Y2 | one alternating ±180° period right after detection (16 s at 45°/s), then the original heading held |

- Limits: yaw rate ≤ 45°/s (PX4 MPC_YAWRAUTO_MAX default) and a bounded yaw acceleration; the
  straight path continues during the manoeuvre (multirotor translation is independent of heading).
- Question: does one short, realistic yaw manoeuvre after the loss extend the safe distance? The
  output is the help / hurt map over wind × model error, per estimator.
- The continuous-sweep results (R0–E3: it helps only for σ_u ≲ 0.1 m/s with an accurate drag model)
  are cited as the upper-bound / limit result, not re-run.

Each baseline is first verified against the behaviour its paper reports (sanity check in ENV0)
before any comparison. This prevents the reviewer objection "the baselines were implemented badly".

## 5. Stages and gates

| stage | content | gate (criteria committed before runs) | budget |
|---|---|---|---|
| **ENV0** | Code: open-loop multi-estimator evaluation on one flight; A0 / A2 / A3 implementations; distance-indexed logging to 600 s / 1000 m; speed and yaw factors; hybrid drag-residual NN (training on calibration seeds, unit test on a planted residual). Unit tests and baseline sanity checks. | Tests pass. Each baseline reproduces its known qualitative behaviour (A0 diverges ∝ t²–t³; A2 bounded velocity error with an accurate linear drag). | 1–2 days |
| **ENV1** | Dev run (seeds 92101–92150, N = 50): the main grid (wind × speed) for all algorithms plus the one-at-a-time model-error cases. Figures and tables generated from results/. | Pipeline verified; the envelope figures are produced; the rankings are reported as dev only. | about 1–2 days of compute |
| **ENV2** | Held-out run (calibration seeds 94001–94200, N = 200), frozen configuration. These are the numbers the paper reports before the test stage. | Pre-registered comparisons (ours vs A1, A2 per condition): reported with HL + CI. A claim is made only where the CI excludes 1. | about 3–4 days of compute |
| **ENV3** | 6-DoF spot check (B3 simulator): base + 3 conditions, ours vs A1. | The ranking and the D_ε order agree with 2D. | 1 day |
| **ENV4** | Frozen test (test seeds 93201–93400, test wind days), run once. | The paper numbers. | 2–3 days |
| Writing | Paper draft from the frozen results. | | |

## 6. Discipline (unchanged repo rules)

- Criteria and scripts are committed before every run. No threshold is changed after the results.
- Dev and test are separated. Test seeds and test wind days are used only in ENV4.
- PASS / FAIL is reported with numbers. A FAIL is reported with a cause hypothesis; it is not
  silently fixed.
- **Out of scope** unless the user decides otherwise:
  - return / re-entry procedures (C);
  - new yaw-excitation designs;
  - new learned models beyond Abl-3;
  - other platforms.
