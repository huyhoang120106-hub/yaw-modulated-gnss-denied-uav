# S5 work tickets (from `S5_design.md`, 2026-12-13)

One ticket per item. Fields as `analysis/NOI_QUY.md` §3: **Việc · Đầu vào · Đầu ra · Xong khi · Không được · Hạn**.
Each ticket has two hands: **nv-kiem-thu** writes the tests first (they must fail before the code exists), then
**nv-lap-trinh** writes the code until they pass; the head of Engineering reviews the diff (skill `code-review`)
before the next ticket uses it. Interfaces and file names are those of `S5_design.md` §1–7; do not rename.

Common to every ticket (not repeated below):
- Read `CLAUDE.md`, `S5_design.md` §0 and the item's section, `analysis/LESSONS.jsonl` (lessons of 2026-11-29 on
  wrong line numbers, 2026-12-04 on struct fields set silently, 2026-12-03 on MATLAB per-section test semantics).
- **New files only.** Never edit `estimator/e3_*.m`, `experiments/p3d/p3_*.m`, `experiments/wpn/*`, `experiments/p2/*`,
  `estimator/e1g_*`, `e2_*`, `e1h_wind`, `akf_*`, `wps_*`, nor `ci/sim_request.json`.
- R2022b and Octave: no `arguments` blocks, no string arrays / double-quoted strings, no `contains`, `startsWith`,
  `jsondecode`; tests are scripts with no local functions, each section independent (MATLAB runs sections
  separately: define every variable a section uses inside it, or at the top before the first `%%`).
- No number in a function body: values in `config/p3n_params.m` / `config/p3n_flyers.m` with one tag
  (`SOURCE:` / `STATE:` / `RANGE:` / `NUMERIC:` / `CHECK`); run `p3_param_classes` on each new config file.
- Estimator files never take or read truth.
- No flight, no GitHub run. Octave only for tests of a few seconds:
  `octave-cli --eval "cd('<repo>'); addpath('checks'); add_project_paths; addpath('experiments/p3d'); run('tests/<test>.m')"`.
- Done = tests pass in Octave, output pasted, `p3_param_classes` clean, the head of Engineering's review PASS. Commits
  by the director only.

---

## Tier 1 — independent of RN (start now)

### T-W — segment wind in 3D (0.5 lượt)
- **Việc:** the 150-segment wind in 3D at 1:1 time, horizontal and vertical, MoTUS vertical by Dryden.
- **Đầu vào:** `S5_design.md` §2; `data/s3_segments.csv`, `data/s3_wind.mat` (`segs_cms` 150 × 3 × 32000 int16 cm/s,
  N-E-D toward, fs 20); `wpn_simulate.m:341-355` (2D segment read), `:990-996` (2D interpolation); `p3_mission.m:42,
  56-59, 208-216`; `wind/dryden3_disc.m`.
- **Đầu ra:** `experiments/p3d/p3n_seg_table.m`, `wind/p3n_wind_seg.m`, `wind/p3n_wind_at.m`; `tests/test_p3n_wind.m`.
- **Tests (nv-kiem-thu, first):**
  1. `p3n_seg_table`: 150 rows; `source` counts asit 58, motus 33, wfip2_z21_son21m 59; every `split` is
     `calibration/dev`; seeds 92651–92800 in order.
  2. `p3n_wind_at` horizontal on rows 1, 60, 150 at 100 random times in [0, 1500] s equals
     `wd(:, i0+1).*(1-fr) + wd(:, i0+2).*fr` with `tt = t*fs, i0 = floor(tt), fr = tt - i0` (≤ 1e-12).
  3. A MoTUS row: `W.vert` is `'dryden'`, `W.wz` empty, `W.sigma_w` equals `sr.sigma_u * p3.wind.sigma_w / p3.wind.sigma_u`
     (≤ 1e-12). An ASIT row: `'measured'`, `abs(mean(W.wz)) <= 1e-12`.
  4. `T_need` longer than the segment raises an error whose identifier is `p3n_wind_seg:short`.
- **Xong khi:** 4 tests pass in Octave; review PASS.
- **Không được:** read the bank's test days (none in this file; the loader must assert `split` starts with
  `calibration`); change B3e's hold in `p3_mission.m`.

### T-S — sensors, draws, truth drag (1 lượt)
- **Việc:** S5's added draws on a new stream, 3-axis real vibration, GNSS velocity, the zone rule, tdb2a in 3D.
- **Đầu vào:** `S5_design.md` §3; `sensors/p3_draw_run.m:16-51`; `p3_mission.m:85-97, 233-254`;
  `wpn_simulate.m:207-212, 220-229, 399-403, 1025-1031`; `env_run.m:216-219, 231-246`; `wpn_params.m:123`;
  `data/vib_real3.csv`, `data/README_vib.md:31-39`; `p3_run.m:29-39`.
- **Đầu ra:** `sensors/p3n_draw_run.m`, `sensors/p3n_sensors.m`, `config/p3n_params.m` (sensor and truth-drag part),
  `model/p3n_truth_drag.m` (`pl = p3n_truth_drag(pl, u_td, n3)`); `tests/test_p3n_sensors.m`.
- **Tests (first):**
  1. For seeds 1, 2, 3: every field of `p3_draw_run(p, p3, s, T)` equals the same field of `p3n_draw_run` (`isequal`).
  2. `p3n_draw_run` takes its added draws from `rand_stream(seed + 700000)` in the order `u_td (2), u_gv (1),
     u_vib (2), Ngv (3 x ng)`: recompute them in the test and compare (`isequal`).
  3. Zone rule on a scripted truth path: no `zg` / `zv` when `k >= k_loss` and `x(1) >= s_e`; a fix at the first GNSS
     epoch with `x(1) < s_e`; every epoch before `k_loss` has a fix.
  4. Vibration: for vehicle v and offset o, the x, y columns added equal rows of `vib_real.csv` (the 2D replay),
     z equals `vib_real3.csv` column az of the same rows.
  5. tdb2a: shares in [0.68, 0.98]; `D1(3,3)/D1(2,2) == M(3)/M(2)` (z = y share); D1, D2 equal the formula of
     `wpn_simulate.m:400-403` (≤ 1e-12). Case `'L'` gives `D1 = linear_fit.D1`, `D2 = 0`.
  6. `p3_param_classes('config/p3n_params.m')` returns `bad` empty.
- **Xong khi:** tests pass; review PASS.
- **Không được:** change any B3 stream or its order; give the GNSS velocity to a flyer that does not ask for it
  (the sensor block produces it; the flyer configuration decides whether it is used).

### T-E — e3x core and its Jacobians (1.5 lượt)
- **Việc:** the extended E0-3D core: mixed drag, `kd_meas 'inflate'`, per-axis R_acc, settable wind law incl. an inert
  vertical mean-wind slot (state 39).
- **Đầu vào:** `S5_design.md` §4; `estimator/e3_*.m` (all, frozen reference); `wps_ekf_step_aug.m:115-138`;
  `tests/test_e3.m` (template).
- **Đầu ra:** `estimator/e3x_index.m`, `e3x_drag.m`, `e3x_dyn.m`, `e3x_meas.m`, `e3x_step.m`, `e3x_init.m`,
  `e3x_model.m`; `tests/test_e3x.m`; a symbolic derivation `analysis/s5_e3x_jac.m` (Symbolic Math Toolbox / Octave `symbolic`, as the other
  `analysis/` scripts; derives Ab, Fkd and errors if they differ from the formulas of §4).
- **Tests (first):**
  1. **J:** at 20 random states (as `test_e3.m`, plus `D1 = diag([0.3 0.25 0.3])`, `d0 ≠ 0`, `wz ≠ 0`): F rows v, th
     and H vs central differences, max relative error ≤ 1e-4. Also one state with `|vb| < jac_floor` (Ab = -D1k).
  2. **E:** with D1 = 0, d0 = 0, `kd_meas = 'schmidt'`, `R_acc = [r; r]`, `P0(39,39) = 0`, `q_wz = 0`: 2000 steps
     (10 s at 200 Hz) of a synthetic sensor stream with a GNSS fix every 40 steps and baro every 10: states 1:39 and
     P(1:38,1:38) equal `e3_ekf_step` (≤ 1e-10); state 40 stays 0.
  3. **I:** with `'inflate'`, the R used equals `Rm + H_kd P_kd H_kdᵀ` and the kd columns of H are 0 (≤ 1e-12).
  4. **Q:** set `em.sig_h, tau_h, q_wbar, sig_v, tau_v, q_wz` to new values between two steps: the second step's Q
     blocks equal the formulas of `e3_ekf_step.m:24-35` with the new values.
- **Xong khi:** tests pass; `s5_e3x_jac` runs without error; review PASS (incl. the head's independent check with skill `sympy`).
- **Không được:** edit `e3_*.m`; give state 39 a non-zero prior or q by default (its use waits for Q1).

### T-M — the NM mission in 3D (3 lượt; starts when W, S, E pass)
- **Việc:** the mission state machine and the 200 Hz loop with the flyer interface of `S5_design.md` §1.
- **Đầu vào:** `S5_design.md` §1, §5; `p3_mission.m` (the loop to refactor into new files), `p3_mission_ref.m`;
  `wpn_simulate.m:1895-2000` (relearn_mission), `:2002-2177` (relearn_leg, branch `'nm'` at `:2061-2141`),
  `:2335-2399` (mis_check), `:2418-2479` (mis_ref); `nm_cells.m:21-22`, `s3_cells.m:94-121`; `env_run.m:52-53`.
- **Đầu ra:** `experiments/p3d/p3n_setup.m`, `p3n_advance.m`, `p3n_ref.m`, `p3n_check.m`, `p3n_mission.m`,
  `p3n_run.m`; `estimator/p3n_flyer_make.m`, `p3n_flyer_step.m`, `p3n_flyer_nav.m`, `p3n_flyer_log.m` (kind `'e3x'`
  only in this ticket); `config/p3n_flyers.m` with one configuration `'e3x0'` (E0-3D settings on e3x);
  mission values added to `config/p3n_params.m`; `tests/test_p3n_mission.m`.
- **Tests (first):**
  1. `p3n_ref` vs the 2D `mis_ref` formulas copied into the test (segments, figure-eight with and without `f8_yaw`,
     yaw turn) at 200 random times, ≤ 1e-12; p and v continuous at every segment switch (jump ≤ 1e-9).
  2. Truth mode: 10 s of `p3n_advance` with the B3 reference and Dryden wind vs `p3_mission(…, struct('mode',
     'truth', 'T', 10, …))`: 1 Hz `p` log equal ≤ 1e-9.
  3. e0 mode, flyer `'e3x0'`, Dryden wind, 10 s: `p_e0` equal ≤ 1e-9.
  4. A scripted short mission (t_loss 20 s, `Tfwd` 5 s, 1 loop of a short figure-eight, horizon 10 s; values set in the
     test's own cfg, marked TEST ONLY) reaches detection, return, regain, back leg, loop, calibration window, run-up,
     entry, in that order (events strictly increasing).
  5. Fallback: with a test edge shift the flight takes the `ret_max` branch and records `fallback = true`.
  6. The mission values in `p3n_params` equal the 2D cell (`nm_cells(1)` relearn struct; `s3_cells('rn')` cell of
     `e2cm`: `loops`, `f8_amp`, `f8_yaw`, `cal_all`).
- **Xong khi:** tests pass (each test ≤ about 60 s in Octave); review PASS.
- **Không được:** flights longer than the tests need; any branch copy of the vehicle state (one flyer, one path);
  `persistent`; reading the flyer's state anywhere except through `p3n_flyer_nav` / `p3n_flyer_log`.

### T-L — 1 Hz log, export, truth isolation (1 lượt; after T-M)
- **Việc:** the result struct (CLAUDE.md rule 7) with `env` in the 2D layout at bank index 1, the 3D export, and the
  static truth-isolation test.
- **Đầu vào:** `S5_design.md` §6; `experiments/p2/ap_export.m` (columns `:50-62`, helpers `dentry`, `lfin`,
  `stoprule`), `experiments/p2/oc_nees.m`.
- **Đầu ra:** `experiments/p3d/p3n_log.m`, `experiments/p3d/p3n_export.m`; `tests/test_p3n_log.m`.
- **Tests (first):**
  1. A planted env (error grows 0.1 m/s along N from the entry, covariance `P = s(t)^2 I` with s planted): L20, cen20,
     ds20/dg20 at c = 1 and 2, nees60 equal the hand values written in the test.
  2. `oc_nees(env, 1, tau0, 60)` on that env equals `e' P^-1 e` at the sample (≤ 1e-12); row 0 of `ev` / `Pp` is NaN.
  3. The export's first 30 + 2·|Wv| + 2·|Wv|·36 + 2 header names equal `ap_export`'s, in order; the 3D names follow.
  4. Truth isolation: the text of every `estimator/e3x_*.m`, `e3g_*.m`, `akf3_*.m`, `e3p_*.m`, `p3n_flyer_*.m`
     contains none of `xt`, `x_true`, `truth`, `wind_true`, `S.x(` (as whole tokens).
- **Xong khi:** tests pass; review PASS.
- **Không được:** change `ap_export.m` or `oc_nees.m`.

### T-e0p0 — PX4 EKF2-class spec (Phòng Nghiên cứu, nv-tai-lieu; parallel to tier 1; 1 lượt)
- **Việc:** `analysis/staged/env/E0P_spec.md`: states, process noises, fusions (GNSS position and velocity,
  barometer, heading / 3-axis magnetometer, drag specific force with BCOEF / MCOEF), innovation gates, defaults,
  behaviour after `EKF2_NOAID_TOUT`, from **one named PX4 release**, each value with file and line.
- **Đầu vào:** decision 2026-12-04 #6; `analysis/staged/env/EK_audit.md`; the PX4 repository at that release tag.
- **Xong khi:** every value has file:line at the named tag; Kiểm định re-reads 10 random values; open points listed.
- **Không được:** values from memory; a release not named; code.

---

## Tier 2 — OURS (e2cm, frozen RN rev. 7) and its ablation e0cm; independent of RN's competitor choice

### T-P — noise awareness for e3x (0.2 lượt; after T-E)
- **Đầu vào:** `S5_design.md` §7 P; `estimator/e1g_pre.m`; `tests/test_e1g.m`.
- **Đầu ra:** `estimator/e3g_pre.m`; `tests/test_e3g_pre.m`.
- **Tests:** (1) `noise_adapt` false: `em.R_acc` unchanged; (2) on white noise of known variance per axis
  (synthetic, seeded) `em.R_acc - R_acc0` converges to the excess within the tolerance `test_e1g.m` uses;
  (3) equals `e1g_pre`'s `ob.Ram(1:2,1:2)` diagonal on the same samples (≤ 1e-12).
- **Không được:** adapt a z accelerometer R (e3x has none).

### T-Q — E1G_POST and the E2 law in 3D, horizontal (1.5 lượt; after T-E, T-P; vertical waits for Q1)
- **Đầu vào:** `S5_design.md` §7 Q; `estimator/e1g_post.m` (2D indices at `:31, 81-82, 89-92, 117, 122, 161, 175-181`),
  `e2_air_velocity.m`, `e2_wind_law.m`, `e1h_wind.m`; `wpn_simulate.m:2927-2943` (e2cm / e0cm settings);
  `experiments/p2/e1g_params.m:27-63`.
- **Đầu ra:** `estimator/e3g_post.m`, `estimator/e3_air_velocity.m`, `estimator/e3_wind_law_v.m`;
  `config/p3n_flyers.m` configurations `'e2cm'` and `'e0cm'` (horizontal law; vertical per Q1);
  `tests/test_e3g_post.m`.
- **Tests:** (1) `e3_air_velocity` with `vbz = 0` equals `e2_air_velocity` on 50 random inputs (≤ 1e-10), recovers a
  planted 3D airspeed (≤ 1e-8); (2) `e3_wind_law_v(t, wz, g)` equals a one-axis half-structure-function fit written
  in the test (same lags, grid, NNLS); (3) at zero tilt and zero vertical velocity, `e3g_post`'s samples
  (`e2_t`, `e2_W`, `Uc`, `Ac`, `Tc`) equal `e1g_post`'s on the same synthetic block data (≤ 1e-10); (4) a law update
  writes `em.sig_h, tau_h, q_wbar` (floored as `e1g_post.m:177,181`) and with `e2_apply` false leaves them;
  (5) nothing accumulates from `k_loss` on.
- **Không được:** port 2D-only switches (oracles, e1k, e1j, rehearsals, `cal_sig_set`, BR); invent a vertical
  observation (Q1 open).

### T-C — drag calibration in 3D (1.5 lượt; after T-E)
- **Đầu vào:** `S5_design.md` §7 C; `estimator/e1g_dragfit_sm.m` (rotation `:241-243`, Jacobian `:285`),
  `e1g_dragfit.m`; `tests/test_e1g_dragfit_sm.m`, `tests/test_e1g_dragfit.m`.
- **Đầu ra:** `estimator/e3_dragfit_sm.m`, `estimator/e3_dragfit.m`; `tests/test_e3_dragfit.m`.
- **Tests:** (1) **U2** with `RB(:,:,j) = Rz(psi_j)` and `U(3,:) = 0`, outputs equal the 2D functions on the planted
  data of the two 2D tests (every field of `cal`, ≤ 1e-10); (2) synthetic tilted data (tilt 10–25°, seeded) with
  known L, Q and M laws: `c` within 5 %, the right form; (3) J-C1: the residual Jacobian vs central differences,
  ≤ 1e-6 relative.
- **Không được:** change the form choice, holdout or `sig_rel` rules.

---

## Tier 3 — competitors (set fixed 2026-12-05; readings / memory / q from RN)

### T-A — IAE-R / VB on e3x (1 lượt; after T-E, T-P, T-C; base per Q2)
- **Đầu vào:** `S5_design.md` §7 A; `estimator/akf_ekf_step.m:105-169`, `akf_init.m`, `experiments/p2/akf_params.m`;
  `tests/test_akf.m`, `tests/test_akf_memory.m`; `wpn_simulate.m:3131-3151`.
- **Đầu ra:** `estimator/akf3_step.m`, `estimator/akf3_init.m`, `estimator/akf3_group_update.m`; flyer kind `'akf3'` in
  `p3n_flyer_*`; configurations `'iaer'`, `'iaert'`, `'vb'`, `'vbt'`; `tests/test_akf3.m`.
- **Tests:** (1) **K** before any window is full, `akf3_step` equals `e3x_step` (≤ 1e-10); (2) the ported window means
  and VB fixed point of `test_akf.m` on a planted residual series; (3) three groups (am 3, baro 1, GNSS 3), the baro
  group adapts on its own (its R moves, the others' do not, on a planted baro-only residual); (4) non-adaptive
  sequential = batch update (≤ 1e-10).
- **Không được:** settings not in `akf_params.m`.

### T-e0p1 — e0p code (2–4 lượt, GIẢ THUYẾT; after T-e0p0, T-C)
- **Việc / đầu ra:** `estimator/e3p_index.m`, `e3p_model.m`, `e3p_step.m`, `e3p_init.m`, flyer kind `'e3p'`,
  configuration `'e0p'`; symbolic derivation `analysis/s5_e3p_jac.m`; `tests/test_e3p.m`.
- **Tests:** Jacobians vs central differences ≤ 1e-4; a table test: every default equals `E0P_spec.md`; a 10 s static
  hover replay: innovations within the spec's gates.
- **Không được:** start before `E0P_spec.md` passes Kiểm định.

### T-H — E1h / E1hqw10 (0.3 lượt; only if Q4 keeps them)
- Configurations in `config/p3n_flyers.m` (`wfit` in `e3g_post`, `q_wbar × 10`); tests as T-Q (3)–(4) with `wfit`.

---

## Before any 3D flight (5f pilot, 5g smoke)

### T-K0 — `analysis/staged/env/S5_criteria.md` (head of Engineering with the director)
- Staged checks of `S5_design.md` §8 with thresholds, seeds (Q6), flyers (from RN), run sizes for 5f / 5g, the W 20
  main / W 50 logged rule, committed **before** any 3D flight. Flights go to GitHub (skill `gh-sim`, Phòng Vận hành).
