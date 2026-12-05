> **Draft written by a read-only helper agent on 2026-11-29. Not yet a plan of record. Checked so far:**
> - **The substance holds where checked:** E0-3D's drag is quadratic only (D2 x kd), and the measured-series reader is in `p3_mission.m` around lines 51-62.
> - **Some line numbers are wrong:** `e3_drag.m` has 17 lines, not 298-308, and `e3_ekf_step.m` has 99. Re-check every file:line before use.
> - **The run-time estimates** come from a short Octave timing only.

> **Update 2026-12-04 (user decisions, `analysis/decisions.md`):** the six Section 2 decisions are taken: 1:1 time
> base; Dryden vertical for MoTUS; z vibration re-extracted from the public logs; E2's law horizontal AND vertical (revised the same day; vertical ablation on the 117 measured-w segments); barometer its
> own IAE / VB group; e0p = a full PX4 EKF2-class baseline (new item, several days). The flyer list of Section 1 is
> out of date: since RN the flyers are e2cm (OURS, frozen: 60 m figure-eight with heading changes, all-loop smoothing
> calibration `e1g_dragfit_sm`, KM claim, `kd_meas` inflate), e0cm (its ablation, `e2_apply` false), e2o, and the
> competitors on their path and ours with their best memory. Which of them fly in 3D is chosen from RN's result
> (dev), before S6. Required S7 sensitivity: truth drag = CB's linear fit, every flyer.

# S5 port plan: NM mission, 9 flyers, measured 3-axis segments in 3D (read-only survey, 2026-11-29)

## 0. What 3D has now

- **Plant and control** (B3a PASS): `p3_truth_step`, RK4 at 2.5 ms, `p3_controller` at 200 Hz, SK8-X with `p3_sk8px4`. The flight is one monolithic loop (`experiments/p3d/p3_mission.m:133-267`) with a time-based loss: GNSS is denied for `kk >= k_loss` (`:251`). Nothing in it lets the mission branch or react to events.
- **E0-3D** (B3b PASS, J 2.6e-9): `estimator/e3_*`, 38 error states. Its drag is **quadratic only**, `fd = -|vb| D2 kd vb` (`e3_drag.m:298-308`). R_acc is one scalar for x and y (`e3_ekf_step.m:165`). Q is rebuilt from `em` every step (`:137-153`), so a wind law only needs to change `em.sig_h`, `em.tau_h` and `em.q_wbar`.
- **Wind**: mean + 3-axis Dryden. A 3-row measured series path also exists already: B3e, `p3_mission.m:51-62,218-224`, read at a Taylor rate `kT` (`p3_run.m:114-124`). B3e has criteria but no report, so this path has never been verified in a report.
- **1 Hz log**: truth p, v, R, tilt, wind plus `p_e0` / `v_e0` (`p3_mission.m:143-158`). L* is taken from the time of the loss (`:159-183`), and the flight stops once every W has been violated (`:180`).

What 3D does not have:
- no zone edge, regain, return, back leg, figure-eight or run-up;
- no GNSS velocity;
- no real-vibration replay;
- no per-seed truth drag (`tdb2a`);
- no E1G / E2 / IAE / VB / rehearsal code;
- no position covariance in the log.

## 1. Items

| # | item | exists in 3D | missing | reuse from 2D | re-derive | effort |
|---|---|---|---|---|---|---|
| W | **segment wind, 3 rows, 20 Hz, 1600 s** | 3-row series reader (`p3_mission.m:51-62,218-224`), vertical mean removed (`:57-59`) | loader for `data/s3_wind.mat` (`segs_cms` 150×3×32000 int16 cm/s, NED toward); `kT = 1`; a vertical wind for MoTUS | the S3 selection and feasibility rule (`experiments/p2/env_run.m:159-166`; `wpn_simulate.m:342-355` reads the segment 1:1 in time and asserts its length) | – | 0.5 d |
| S | **sensors and truth** | IMU, baro, GNSS position (`p3_mission.m:232-255`) | GNSS Doppler velocity (2D: `wpn_params.m:123`, `wpn_simulate.m:1009-1014`; needed by E1G_POST and the calibration); vib library replay (`wpn_simulate.m:219-228`); `tdb2a` per-seed linear share in [0.68, 0.98] (`env_run.m:176-178`), z = y as in `p3_run.m:32`; GNSS available iff true x < edge | draws and groups | z vibration: `data/vib_real.csv` has **only ax, ay** | 1 d |
| E | **e3x core**, a new file (E0-3D stays as B3b) | `e3_*` | mixed drag d0 + D1 v + D2 \|v\| v with kd scaling both (as `akf_ekf_step.m:38-46`); per-axis R_acc; settable gust and q; D1 in the controller feed-forward (`p3_mission.m:190-191`) | – | **3D Jacobians** of the drag rows in F (`e3_dyn.m:234-245`) and H (`e3_meas.m:271-284`): Ab = -(D1k + D2k(\|v\|I + v vᵀ/\|v\|)), Fkd = -diag((D1 + \|v\|D2) vb) | 1 d |
| P | **E1G_PRE** (noise awareness) | – | per-axis R_acc for x and y from E.dn | `estimator/e1g_pre.m` unchanged (2D acc vector = acc(1:2)) | – | 0.2 d |
| Q | **E1G_POST / E2 law / E1h wfit** | – | `e3g_post`: 2D indices hard-coded (`e1g_post.m:90,110-121,159-163`: x(7) heading, x(13:14) mean wind, x(15:16) gust, x(3:4) v, x(8:9) bias, oc.Qd); in 3D these are R̂ (full), nominal 17:18 / 19:21 (error 16:17 / 18:20), v 4:6 | `e2_wind_law.m` and `e1h_wind.m` unchanged (body x, y inputs) | body airspeed and GNSS velocity through the full R̂ (tilt), not rot2d(ψ) | 1.5 d |
| C | **E1G_DRAGFIT** (all flyers) | – | 3D wrapper: per fix the body x, y airspeed from R̂ᵀ(u₃ − ŵ₃) | `e1g_dragfit.m` least squares, holdout and form choice; application block `wpn_simulate.m:1157-1199` | the regressor uses the 3D body airspeed (in 2D, `fitw` rotates by ψ only) | 1 d |
| A | **IAE-R, IAE-R(s), VB, VB(s)** | – | `akf3_step`: the e3x model with sequential group updates | `akf_init.m`, `group_update` / `win_push` / `kf_update` (`akf_ekf_step.m:105-164`), `akf_params.m` (N 20, T 20 s, VB 2 iterations), member settings `wpn_simulate.m:2790-2810` | groups: am = acc x, y + heading (3 rows, as 2D); GNSS **3 rows** (2D: 2); **barometer = new group** | 1 d |
| H | **E1h, E1hqw10** | – | settings only | `wpn_simulate.m:2616-2618, 2688-2702` (q × 10 → `em.q_wbar × 10`) | – | 0.2 d |
| R | **E1hd rehearsals** | – | clones of e3x without GNSS (baro kept); the real-outage record at regain; drift applied after the loss with the heading tolerance | `reh_step`, `reh_cands`, `reh_gust`, `reh_choose`, `reh_drift` (`wpn_simulate.m:2858-3126`), application (`:1203-1249`), real outage (`:1073-1087`). These are **local functions**: copy them to `estimator/e3_reh_*.m` | `reh_gust` maps onto em; the drift stays horizontal NED | 1.5 d |
| M | **NM mission** | – | the 3D loop recast as `S = p3_advance(S, k_end)` with an explicit state; `p3_nm_mission.m` as a sequential state machine. It needs no branching: one flyer per flight and one manoeuvre, unlike 2D's `relearn_mission`. It covers detection at the first missed fix (`wpn_simulate.m:391`), return (Tv = 2 T_ramp), stop 25 m before the learned edge, fallback ≤ 120 s plus re-anchoring 2 s after regain, back leg 150 s, 2–4 Gerono loops with the settling rule, the calibration window (last loop + speed-up + 10 s), `rh_hold` / `rh_last`, run-up, final pass of 300 s | `relearn_mission` / `relearn_leg 'nm'` (`:1729-1978`), `mis_check` (`:2136-2200`), `mis_ref` + f8 (`:2219-2266`), settings `nm_cells.m:20-31` | reference as 3D p, v, a at fixed altitude with ψ held; the persistent `p3_mission_ref` (`:313-318`) is not usable | 2.5–3 d |
| L | **logging** | 1 Hz truth plus E0 | per flyer at 1 Hz from the first loss: error vector (3), P_pos (6 unique), the distance d from the edge point, its own wind estimate (also in the GNSS phase, for the map features of S4: vibration estimate, gust law, calibration wind), E2 law at the entry, cal struct, number of loops and rehearsals, residual bias at both losses | write `env.t/ev/Pp/e/d` in the 2D layout (`wpn_simulate.m:1374-1406`) so that `oc_nees.m`, `nm_summary.m` and `s3_summary.m` run unchanged on the horizontal 2-DoF NEES; add a 3-DoF NEES as logged only | – | 1 d |

## 2. Decisions to take before coding (rule 10: ask, do not choose silently)

1. **Time base of the segment.**
   - 2D S3 reads the tower series 1:1 in time. B3e reads it at the Taylor rate `kT`.
   - With `kT > 1` a 1600 s segment does not cover an NM flight of about 850–1600 s.
   - Proposal: use 1:1, as in 2D.
2. **Vertical wind of the MoTUS segments.** 33 of the 150 S3 segments have w ≡ 0 (checked in Octave; ASIT σ_w ≈ 0.49 m/s, WFIP2 ≈ 1.0 m/s). Options:
   - Dryden vertical with σ_w = σ_u × the MIL ratio, as B3b light;
   - drop MoTUS from 3D.
3. **z vibration.** The library has only ax and ay. Options:
   - datasheet white noise only on z, stated as a limitation;
   - re-extract z with `experiments/rv1/rv2_library.py` from the 12 public Flight Review logs listed in `data/README_vib.md`. If the network blocks this, write instructions for the user.
4. **E2's vertical gust slot.** Proposal: the law is horizontal (as in 2D), and the vertical σ follows σ_h × the MIL ratio, the same for every flyer.
5. **IAE / VB groups.** Whether the barometer gets its own adapted group, or keeps a fixed R.
6. **E0 (PX4) = e0p.** The port is E0-3D + calibration, with no noise awareness and no gust fit. B3_plan.md promised "a PX4 EKF2-class baseline … before B4", and that baseline was never built.

## 3. Run time

**Measured here (Octave, this container):**
- `e3_ekf_step` takes 2.46 ms per step, i.e. 0.49 wall-s per simulated second;
- truth (2 RK4 substeps) + controller takes 0.47 wall-s per simulated second;
- with sensors and logging, about **1.0–1.1 wall-s per simulated second**.

This agrees with B3b: about 470–490 s per flight, for t_loss + 20–300 s simulated, stopped at the last violation.

**Length of one NM flight (simulated time):**
- t_loss (mean 360 s);
- return about 25 s (fallback up to +120 s);
- back leg 155 s;
- 2–4 loops at 45 s;
- run-up about 160 s;
- final pass 300 s.

That is about **1120 s on average** (850–1600 s).

| flyer | Octave wall per flight |
|---|---|
| E0p | ≈ 1250 s |
| E2, E1h, E1hqw10 | ≈ 1300 s each |
| IAE-R (×2) | ≈ 1450 s (3 sequential updates) |
| VB (×2) | ≈ 1600 s (2 iterations on every am update) |
| E1hd | ≈ 1600 s (4 clones over about 150 s of rehearsals) |

**One segment** × 9 flyers ≈ 12,800 s, about 3.6 core-hours in Octave. **150 segments × 9 = 1350 flights ≈ 530 core-hours in Octave.**

**On the user's MATLAB:**
- In 2D, an NM flight took 760–1005 s in Octave (`NM_pilot.txt:47,70`), while RC ran 66 flights/h on the user's MATLAB. That is about 16× the Octave throughput, workers included.
- Applying 16× to 3D gives **about 35 h for 1350 flights**.
- The 3D code is dominated by 38×38 dense algebra, where the MATLAB/Octave gap is smaller. A realistic range is **35–90 h**.
- **S8 (600 × 9 = 5400 flights) and S7 (calibration, 600 segments) are each about 4× that: 140–360 h.** S6 must size them.
- Possible savings, to be fixed in criteria before any run:
  - drop the E1hd/VB extras from the calibration run;
  - parallel workers;
  - stop the final pass early once W 50 is violated and τ ≥ the largest NEES horizon. This would interact with the safety map, which needs the error path along the pass.

## 4. Order of work, with checks (B3b style: criteria committed first; on FAIL, diagnose, fix, re-check on fresh seeds)

Dev seeds: a new 92xxx block, with its purpose written before use. Blocks I and J (92601–92800) are taken, so 928xx is suggested; check `analysis/decisions.md` first.

| step | content | check (pass) |
|---|---|---|
| **5a** | wind W + sensors S + truth `tdb2a` + the `p3_advance` refactor | **W1** the truth wind at the vehicle equals the segment sample (≤ 1e-9) and its horizontal part equals 2D's `C.wd`. **W2** the flyable set by 2D's test is identical to `s3_segments.csv`. **A** the B3a A1–A7 suite gives the same numbers after the refactor (≤ 1e-9, truth feedback). **G** zone GNSS: no fix beyond the edge, fixes from the first step back over it |
| **5b** | e3x core | **J** Jacobians vs central differences, 20 random states with D1 ≠ 0 (≤ 1e-4; extend `tests/test_e3.m`). **E** with D1 = 0 and nominal settings, e3x equals `e3_ekf_step` on a 120 s replay (≤ 1e-10) |
| **5c** | P, Q, C, H | **U1** `e2_wind_law` / `e1h_wind` called unchanged (unit tests pass). **U2** at zero tilt the 3D dragfit equals `e1g_dragfit` (≤ 1e-10); on synthetic tilted data with a known L / Q / M law it recovers c within 5 % and the right form. **U3** an E2 law changes em, and Q follows it |
| **5d** | A (IAE / VB) | **K** with adaptation off, `akf3_step` equals e3x (≤ 1e-10); a port of `tests/test_akf.m` (window means, VB fixed point) |
| **5e** | R (E1hd) | **D** the copied `reh_drift` / `reh_choose` reproduce the 2D outputs on rehearsal logs saved from an S3 2D flight (`results/env/s3_*.mat`, `env.reh`) to ≤ 1e-12; clones get no GNSS (assert) |
| **5f** | M + L, Octave pilot on 3 segments (one per class), 9 flyers | **N1 mechanics**: every phase reached; calibration applied for every flyer (`cal.ok` logged); no rehearsal before the loss or after `rh_last`; E1hd has ≥ 3 completed rehearsals; the fallback path is exercised by a test edge shift (as `wpn_simulate.m:1768-1770`). **N2 logs**: ev / Pp / d complete from the entry to 300 s; `oc_nees` / `s3_summary` run unchanged. **N3** run time recorded |
| **5g** | smoke, as B3c (9 flyers × 5 segments) | **S** all finite; pre-loss horizontal error median ≤ 3 m; share entered reported; L* > 0. Reported, not gated: the 3D / 2D L* ratio per flyer on the same segment and seed |

**S5 PASS = 5a–5g pass.** S6 (the pilot that sets the run sizes) follows.

## 5. Risks

- **Run time** (Section 3) is the largest risk: S7 + S8 could take weeks on one machine.
- **The 2D verdict may not transfer.** E0-3D is further from the bound than 2D E0 (B3b: 0.28–0.49 vs 0.34–0.65). E2's law is fitted to its own wind estimate, which in 3D carries tilt and thrust coupling, so the S3 result may not carry over. S5 only makes this measurable.
- **The calibration is more fragile in 3D.** The body airspeed includes the tilt and the vertical gust. NM_pilot already found a degenerate quadratic fit in 2D.
- **Strong segments** (biased to tail- and crosswind) with measured gusts may hit the 45° tilt limit or the rotor clamp. Log `frac_sat` / `frac_clamp`, as in `p3_mission.m:268`.
- **Copied 2D local functions can drift from their originals.** The equivalence checks D and U2 guard against this. `wpn_simulate.m` itself is not changed, so the S3 results stay valid.
- **E1hdc and e2d are not in the S5 list.** Each would add one flyer once R is done (about 0.3 d).

**Total effort: about 11–14 working days of sessions**, plus Octave pilot wall time (5f + 5g ≈ 72 flights ≈ 26 core-hours).

## 6. Added 2026-12-05 (user, `decisions.md`)

- **ArduPilot dead-reckoning failsafe**:
  - a decision-layer baseline, evaluated offline from the same flights;
  - the timeout is fitted on calibration segments;
  - no new flyer.
- **Outage-replay Q tuner** (Goodall / RL-AKF class), a new flyer:
  - practice outages are cut while GNSS is present;
  - Q is set by grid search on the end-of-outage error against the vehicle's own GNSS;
  - no RTK, no DDPG, no new toolbox.
  - Its own staged check comes in 5d (beside IAE / VB): with the grid fixed to one point it must equal e3x (≤ 1e-10),
    and the practice outages must never touch the final pass.
