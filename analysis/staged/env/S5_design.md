# S5 design: port the NM mission and the flyers to 3D 6-DoF (plan of record, 2026-12-13)

Written by the head of Engineering for stage S5 of `analysis/PLAN_v5.md` (the user, 2026-12-13: "làm đi"). Design only:
no code, no flight. It replaces `S5_port_plan_draft.md` as the plan of record; the draft stays as the survey (its
line numbers were re-checked here, corrections in Section 9). Tickets: `S5_tickets.md`.

Governing inputs: `CLAUDE.md`; PLAN_v5 Sections 4–5, 9 (S5 row) and the revision of 2026-12-13 (W 20 main, W 50
logged; C1 = own-bound stop at small tolerance); `decisions.md` 2026-12-04 "the six 3D port decisions", 2026-12-04
"every RN flyer flies 4 calibration loops", 2026-12-05 "3D competitor set made complete"; RN revision 12
(`RN_criteria.md:451-467`).

**Not decided here:** which flyers fly in 3D. That list is chosen from RN's result before S6. Items are therefore
built so that a flyer is a configuration of shared parts, and the order of work puts first what no flyer choice
can change.

## 0. Rules every S5 file follows

- MATLAB R2022b, and every test also runs with `run` in GNU Octave: no `arguments` blocks, no string arrays or
  double-quoted strings, no `contains` / `startsWith` / `jsondecode` (use `strfind`, `strncmp`, `textscan`), no
  local functions in tests (script-based `matlab.unittest`, as `tests/test_e3.m`).
- NED, SI, radians inside code, quaternion Hamilton `[w x y z]`, R body → NED.
- Parameters through struct `p` (and the 3D structs `p3`, `mp`, built from it). No globals, no `persistent`
  (the persistent `p3_mission_ref.m:34-39` is not reused), no numbers written in function bodies: every value lives
  in a parameter file with exactly one class tag `SOURCE:` / `STATE:` / `RANGE:` / `NUMERIC:` / `CHECK`
  (`checks/p3_param_classes.m` is run on every new parameter file).
- **New files only.** Frozen and not edited: `estimator/e3_*.m` (E0-3D, B3b), tag `e0-std`, `experiments/p3d/p3_*.m`,
  `experiments/wpn/wpn_simulate.m`, `estimator/e1g_*.m`, `e2_*.m`, `e1h_wind.m`, `akf_*.m`, `wps_*.m`,
  `experiments/p2/*` (RN is running on them). 2D code is reused by calling it unchanged or, where it is a local
  function or hard-codes 2D indices, by a copy in a new 3D file whose equivalence to the original is a unit test.
- The estimator never reads truth: flyer code (`estimator/e3x_*`, `e3g_*`, `akf3_*`, `e3p_*`) takes only sensor
  samples. A static test (T-L) greps those files for truth fields. Oracles (C0) are mission-side code, off by default
  and refused in judged sets (Section 7).
- Random draws: one `RandStream` per purpose, seed stored. The B3 streams are kept (`p3_draw_run.m:16-51`, seed;
  `p3_mission.m:80`, seed + 500000; `p3_run.m:95`, seed + 600000). S5's added draws use a new stream seed + 700000
  (no `rand_stream(seed + 700000)` exists in the repo, grep 2026-12-13), so every B3 draw is unchanged.

## 1. Architecture

```
p3n_mission (state machine, Section 5 M)
  └─ p3n_advance(S, k_end, C)  ── one loop, 200 Hz, stops at k_end or a mission stop rule (p3n_check)
        ├─ p3n_ref(t, S.mis, C)              reference p, v, a, psi (pre-loss path, segments, figure-eight, yaw)
        ├─ nav = p3n_flyer_nav(S.F)          the flyer's own p, v, R, om, wind, drag model → P3_CONTROLLER
        ├─ wind: p3n_wind_at (segment, 1:1, linear per truth substep) + Dryden vertical (MoTUS only)
        ├─ truth: P3_TRUTH_STEP (unchanged), RK4 substeps
        ├─ sensors: p3n_sensors (IMU + 3-axis real vibration, heading, baro, GNSS position AND velocity, zone rule)
        ├─ S.F = p3n_flyer_step(S.F, sens)   dispatch on S.F.kind: 'e3x' | 'akf3' | 'e3p'
        └─ 1 Hz: p3n_log(S)                  truth and the flyer's own estimate / covariance (truth only for the log)
```

A **flyer** is a struct `F` built by `p3n_flyer_make(name, p, p3, c, fc, x0sens)` from a named configuration in
`config/p3n_flyers.m`; one flyer per flight (no bank, unlike 2D). Kinds:
- `'e3x'`: the extended E0-3D core (item E) + its post block `F.E` (items P, Q, C): E0cm-, E2-, E1h-type flyers;
- `'akf3'`: the e3x core with grouped adaptive updates (item A): IAE-R / VB families;
- `'e3p'`: the PX4 EKF2-class baseline (item e0p), its own state and fusions.

Interfaces (exact; later tickets rely on them):

| function | signature | notes |
|---|---|---|
| `p3n_flyer_make` | `F = p3n_flyer_make(name, p, p3, c, fc, sens0)` | `fc` = `p3n_flyers(name, p, p3)`; `sens0` the first sensor sample (init) |
| `p3n_flyer_step` | `F = p3n_flyer_step(F, sens)` | `sens`: `t, k, gyro (3), acc (3), head, zb ([] or 1), zg ([] or 3), zv ([] or 3)` |
| `p3n_flyer_nav` | `nav = p3n_flyer_nav(F)` | `p, v (3), R (3x3), om (3), wind (3), dm (d0, D1, D2, 3D, kd applied)` |
| `p3n_flyer_log` | `lg = p3n_flyer_log(F)` | `p (3), Pp (3x3), v (3), wind (3), kd (3), law, law_v, cal, dn, Racc, gust (sig, tau), akf` |

The mission sees only these four functions, so M and L do not depend on which flyers are chosen.

## 2. Item W — the segment wind in 3D (no flyer dependence)

**Decisions applied:** 1:1 time base (2026-12-04 #1); MoTUS vertical = Dryden, σ_w = σ_u × MIL ratio, all 150
segments kept (#2).

Files (new):
- `experiments/p3d/p3n_seg_table.m` — `tab = p3n_seg_table(file)`: all 11 columns of `data/s3_segments.csv`
  (`seed,row,class,vib,source,day,seg,start_sample,u_mean_20m,sigma_u,split`); the 2D reader (`s3_cells.m:12-14`)
  keeps 4 columns only and is not changed.
- `wind/p3n_wind_seg.m` — `W = p3n_wind_seg(Bk, sr, T_need, p3)`: from the bank struct (`segs_cms` int16 cm/s,
  150 × 3 × 32000, `fs` 20, components 'north east down (toward)'; checked with `scipy.io.whosmat` / `loadmat`
  2026-12-13) and one table row `sr`: `W.wh` (2 × N, m/s), `W.fs`, `W.src`, `W.vert` = `'measured'` (ASIT, WFIP2: 117
  segments) or `'dryden'` (MoTUS: 33; `w` ≡ 0 there), `W.wz` (1 × N, measured row 3 minus its segment mean, as B3e
  `p3_mission.m:57-59`; empty for Dryden), `W.sigma_w = sr.sigma_u × p3.wind.sigma_w / p3.wind.sigma_u` (the MIL ratio
  as `p3_mission.m:42`). Asserts the segment covers `T_need` (as 2D `wpn_simulate.m:350-351`).
- `wind/p3n_wind_at.m` — `w = p3n_wind_at(W, t)`: horizontal at times `t` by the 2D rule (linear between samples,
  `wpn_simulate.m:992-995`), vertical measured by the same rule; the Dryden vertical is added by the caller.

Truth wind per truth substep i of controller step k: `t = k dt + h i` (i = 1..ns), as 2D. **This replaces B3e's
zero-order hold at `(t + dt)` (`p3_mission.m:219`)** so that the horizontal 3D wind equals 2D's `C.wd` sample for
sample (check W1). The Dryden vertical is stepped once per controller step with `dryden3_disc` (vertical channel
only, `L_w`, V = airspeed, as `p3_mission.m:208-216`) on the B3 draws `D.Ngust`.

Reused unchanged: `dryden3_disc.m`, `dryden3_frame.m`, `p3_wind_case`/`p3_params` (MIL constants).
Jacobians: none.
Tests (`tests/test_p3n_wind.m`): (a) horizontal equals the 2D interpolation formula on 3 rows of the bank at 100
random times (≤ 1e-12); (b) a MoTUS row gives `vert = 'dryden'` and σ_w as above; an ASIT row gives a vertical with
zero mean; (c) the 33 / 117 split from the table; (d) a too-short request raises the assertion.

## 3. Item S — sensors, draws and truth drag (no flyer dependence)

Files (new):
- `sensors/p3n_draw_run.m` — `D = p3n_draw_run(p, p3, n3, seed, T)`: calls `p3_draw_run(p, p3, seed, T)` unchanged
  (so every B3 draw is identical), then from `rand_stream(seed + 700000)` in this fixed order: `u_td` (2: truth
  drag linear share, x, y), `u_gv` (1: GNSS velocity σ within its range), `u_vib` (2: vehicle within the group,
  start offset), `Ngv` (3 × number of GNSS epochs), `u_drag` (3) and `u_gust` (2) only if the flyer needs them
  (E0-3D draws them from seed + 500000 at `p3_mission.m:80-82`; S5 keeps that stream for them).
- `sensors/p3n_sensors.m` — `[sens, Ss] = p3n_sensors(Ss, x, f, k, D, C)`: the B3 sensor block
  (`p3_mission.m:233-254`) plus
  - **3-axis real vibration**: `data/vib_real3.csv` (ax, ay, az; README_vib.md:31-39; ax, ay byte-identical to
    `vib_real.csv`), replayed one sample per 200 Hz step as 2D (`wpn_simulate.m:220-229`); the vehicle drawn within
    the segment's group (table column `vib`, groups by the horizontal per-sample σ, `env_run.m:231-246`); z comes from
    the same vehicle (no separate z group: proposal, see Q8);
  - **GNSS velocity (Doppler)** at each fix: `zv = v_true + s_gv · Ngv`, s_gv per flight uniform in
    `n.gnss_vel.sigma_range` (`wpn_params.m:123`, RANGE), vertical × `p3.gnss.vert` (RANGE, the position's ratio;
    the receiver datasheet gives no vertical figure: GIẢ THUYẾT that the same ratio is acceptable, tagged RANGE);
  - **zone rule** (as 2D `wpn_simulate.m:1027`): a fix (position and velocity) exists iff `k < k_loss` or
    (mission on and the true along-track position `x(1) < s_e`); `s_e` = true `x(1)` at `k_loss`.
- `config/p3n_params.m` — S5 settings with class tags: `truth_drag.range = [0.68 0.98]` (RANGE, B2a D5, as
  `env_run.m:216-219`), `truth_drag.V_ref` (SOURCE B2a), the vibration group bounds `[0.6 1.3]` (CHECK, as
  `env_run.m:235`), stream offset 700000 (NUMERIC), and the mission values of item M.

Truth drag per seed (tdb2a in 3D): `sh = range(1) + u_td × diff(range)` for x, y; **z = y** (as `p3_run.m:32`, RANGE:
no vertical data); `D1 = diag(sh .* M V_ref)`, `D2 = diag((1 - sh) .* M)`, `M = diag(CB D2)`, the formula of
`wpn_simulate.m:399-403`. Case `'L'` (truth = CB linear fit, `p3_run.m:35-37`) kept for the required S7 sensitivity.

Reused unchanged: `p3_draw_run`, `p3_imu`/IMU error model, `p3_truth_step`, `p3_deriv`, `imu_draw_errors`.
Jacobians: none.
Tests (`tests/test_p3n_sensors.m`): (a) `p3n_draw_run` fields shared with `p3_draw_run` are identical (isequal) for 3
seeds; (b) the 700000 stream is used: changing it leaves B3 fields unchanged; (c) zone rule: no `zg`/`zv` at
`x(1) ≥ s_e` after `k_loss`, fixes again from the first epoch back over it; none before `k_loss` is missing;
(d) vib3 replay: the x, y columns equal the 2D replay for the same vehicle and offset; (e) tdb2a: shares inside the
range, z = y, D1/D2 equal the 2D formula; (f) `p3_param_classes('config/p3n_params.m')` returns no bad line.

## 4. Item E — e3x, the extended E0-3D core (no flyer dependence)

E0-3D (`e3_*`, 38 error states, `e3_index.m:9-16`) stays frozen. e3x is a new family that equals it when its
extensions are off (check E). Extensions, each driven by `em` fields (no flag reads truth):

| extension | E0-3D now (verified 2026-12-13) | e3x |
|---|---|---|
| drag law | quadratic only: `fd = -|vb| D2 diag(kd) vb` (`e3_drag.m:5-15`) | mixed `-(d0 + D1k vb + |vb| D2k vb)`, `D1k = D1 diag(kd)`, `D2k = D2 diag(kd)` (the truth's form, `p3_deriv.m:16`; 2D `wps_ekf_step_aug.m:115-120`) |
| drag scale channel | Schmidt consider (`e3_ekf_step.m:66`) | `em.kd_meas = 'schmidt'` (default) or `'inflate'` (stage KM: `R_acc += H_kd P_kd H_kdᵀ`, `H_kd = 0`, as `wps_ekf_step_aug.m:130-138`) — e2cm / e0cm need `'inflate'` |
| accelerometer R | one scalar for x, y (`e3_ekf_step.m:48`) | `em.R_acc` 2 × 1 (per axis; item P writes it) |
| wind process | Q rebuilt each step from `em.sig_h, tau_h, sig_v, tau_v, q_wbar` (`e3_ekf_step.m:20-36`) | the same, plus `em.q_wz` for the vertical mean slot |
| vertical mean wind | no state (`wbar` is N, E: `e3_index.m:9`) | **error state 39 = `wbar_z`** (nominal 40), random walk `q_wz`; inert with `P0 = 0`, `q_wz = 0` (default). Its use is open: Q1 |
| controller feed-forward | `dm.D2 = em.D2 diag(kd)`, D1 = 0 (`p3_mission.m:190-191`) | `p3n_flyer_nav` returns the mixed model with kd |
| process noise of acc. z | `em.acc_nd^2 dt R(:,3)R(:,3)ᵀ` (`e3_ekf_step.m:36`) | unchanged; the real z vibration enters through the measured z specific force (`e3_dyn.m:19`) — its noise awareness for z is item P |

Files (new): `estimator/e3x_index.m` (`ix = e3x_index()`: the e3 layout + `ix.wz = 39`, `ix.n = 39`, nominal 40),
`e3x_drag.m` (`[fd, Ab, Fkd, vr] = e3x_drag(v, R, w3, dm, kd, jac_floor)`, `w3` = 3-vector wind),
`e3x_dyn.m` (`[F, a, om, fb] = e3x_dyn(x, gyro, acc, em)`), `e3x_meas.m` (`[h, H] = e3x_meas(x, em)`),
`e3x_step.m` (`[x, P, info] = e3x_step(x, P, gyro, acc, head, zb, zg, em)`, `info.Racc_used`, innovations for
logging), `e3x_init.m` (`[x, P] = e3x_init(acc, head, zb, zg, em)`, as `e3_init.m` with the mixed drag inverse),
`e3x_model.m` (`em = e3x_model(p, c, p3, u_drag, u_gust, wbar_nom, sigma_nom, fc)`: `e3_model.m` values plus the
D1 / d0 of the estimator's nominal law, `kd_meas`, per-axis `R_acc`, `q_wz`, `jac_floor`).

**Jacobians to derive** (symbolic script `analysis/s5_e3x_jac.m`, Octave-compatible; then central differences in the test):
- J-E1 drag: `Ab = ∂fd/∂vb = -(D1k + D2k(|vb| I + vb vbᵀ / |vb|))` for `|vb| > jac_floor`, else `-D1k`;
  `Fkd = ∂fd/∂kd = -(D1 + |vb| D2) diag(vb)` (diagonal D: `-diag((D1 + |vb| D2) vb)`).
- J-E2 F velocity rows (same structure as `e3_dyn.m:21-29` with the new Ab, Fkd): `G = R Sxy Ab Rᵀ / m`;
  `F(v, th) = -[R fb]× + G [vr]×`; `F(v, wbar) = -G(:, 1:2)`; `F(v, wz) = -G(:, 3)`; `F(v, wg) = -G`;
  `F(v, kd) = R Sxy Fkd / m`.
- J-E3 H accelerometer rows (as `e3_meas.m:14-23`): `Ga = Ms Ab(1:2, :) Rᵀ / m`; columns v, th, wbar, wz, wg, kd,
  ba, Sa; with `'inflate'` the kd columns are zero and the term moves into R.

Reused unchanged: `quat2rot_hamilton`, `a3_trim` (init), `p2d_drag_inverse` (init, with D1), `e3_model` values.
Tests (`tests/test_e3x.m`): **J** F (v, th rows) and H vs central differences at 20 random states with D1 ≠ 0 and
`wz ≠ 0`, max relative error ≤ 1e-4 (the B3b J rule, `B3b_criteria.md`); **E** with D1 = 0, d0 = 0, kd_meas
`'schmidt'`, `R_acc = [r; r]`, `P0(wz) = 0`, `q_wz = 0`: `e3x_step` on a 10 s replay of synthetic sensor samples
equals `e3_ekf_step` on states 1:38 / nominal 1:39 (≤ 1e-10), and state 39 stays 0; **I** `'inflate'` adds exactly
`H_kd P_kd H_kdᵀ` to R and zeroes `H_kd`; **Q** changing `em.sig_h, tau_h, q_wbar, sig_v, tau_v, q_wz` between two
steps changes the step's Q blocks to the new values (the hook E2 uses).

## 5. Item M — the NM mission in 3D (no flyer dependence)

The mission of PLAN_v5 §4.1 and RN, at the fixed altitude `mp.alt` with heading `psi0` held except where stated:
1. normal mission (pre-loss path as the 2D NM mission RN flies: hover, then straight North, no figure-eight, `env_run.m:119-121` `no_fig8`; director 2026-12-13, `n3.mis.pre_fig8 = false`. `true` gives the B3 path of `p3_mission_ref.m:40-47`, WP-R figure-eight + take-off heading sweeps, used only by the parity tests), GNSS lost at
   `t_loss` (draw, `p3_draw_run.m:38`); `s_e` = true `x(1)` at `k_loss`;
2. detection at the first missed fix: `k_det = ceil(k_loss/ge) ge` (`wpn_simulate.m:392`); the learned edge
   `s_eh` = the flyer's own `x(1)` at detection;
3. return nose held: speed reversal over `T_rev = 2 T_ramp` (`wpn_simulate.m:545`), stop `back` before `s_eh`
   (`relearn_mission`, `wpn_simulate.m:1913-1931`); regained when the true position is back over `s_e`;
4. fallback when no fix at the stop point: on back at v until fixes return (at most `ret_max`), re-anchored
   `ret_settle` s after the regain on the flyer's own estimate (`wpn_simulate.m:1947-1977`);
5. back leg `Tfwd` (`wpn_simulate.m:2068-2076`), then **4 figure-eight loops** (RN rev. 8, `s3_cells.m:105`; the
   settling rule is not ported) of half width `f8_amp` from the flyer configuration (60 m for every RN flyer on our
   path, `s3_cells.m:100,119`; the NM-path competitors keep the pre-loss loop) with heading changes `f8_yaw` when the
   configuration says so (`mis_ref`, `wpn_simulate.m:2450-2477`); calibration window = all loops (`cal_all`) or the
   last loop, + speed-up + `cal_tail` (`wpn_simulate.m:2096-2133`);
6. run-up from rest through `s_h` into the zone; **final pass** straight North at v for `horizon` s, logged
   to the end (value open, Q11: NM_criteria.md:32 says 300 s, the 2D code flies 600 s) (no violation stop: C1 is evaluated offline from the pass, RN rev. 12; no flown turn-back, Q10).

Files (new, `experiments/p3d/`): `p3n_mission.m` (`R = p3n_mission(C, seed, fname)`: the sequence above as calls to
`p3n_advance`, one flyer, no branch copies), `p3n_advance.m` (`S = p3n_advance(S, k_end, C)`), `p3n_ref.m`
(`r = p3n_ref(t, mis, C)`: port of `mis_ref` (`wpn_simulate.m:2418-2479`) to 3D p, v, a at `-mp.alt`, plus the
pre-loss path; no persistent), `p3n_check.m` (`[S, done] = p3n_check(S, C, k)`: the 'trial' (regained) and
'reenter' (entered) rules of `mis_check` (`wpn_simulate.m:2335-2399`) and the horizon), `p3n_setup.m`
(`[S, C] = p3n_setup(p, p3, mp, n3, seed, fname, seg)`: params, draws, wind, flyer, initial trim),
`p3n_run.m` (`p3n_run(part, nparts, tag, seeds, cfg)`, one `.mat` per seed and flyer in `results/p3n/`; driver for
the GitHub workflow, item for Vận hành at S5g).
Mission values in `config/p3n_params.m`, each tagged with its 2D source: `back` 25 m, `Tfwd` 150 s, `cal_tail`
10 s, `ret_max` 120 s, `ret_settle` 2 s (`nm_cells.m:21-22`), `loops` 4 (`s3_cells.m:105`), `reenter_max` 30 s
(`env_run.m:53`), `horizon` (CHECK, value per Q11), `T_ramp` from `wpr_params` (`wpr_params.m:28`), figure-eight timing from the
pre-loss trajectory (`C.qb0.traj` in 2D). A unit test asserts these equal the 2D cell values, so they cannot drift.

Reused unchanged: `p3_controller`, `p3_truth_step`, `p3_trim`, `wpr_reference`, `yaw_policy`, `wrap_pi`.
Jacobians: none.
Tests (`tests/test_p3n_mission.m`, all ≤ a few seconds in Octave, flyer = `'e3x'` with E0-3D settings):
(a) `p3n_ref`: segments and figure-eight equal the 2D `mis_ref` formulas at 200 random times (a 2D copy of the
formulas inside the test, ≤ 1e-12), continuity of p, v at every segment switch; (b) truth-feedback mode: 10 s of
`p3n_advance` with the B3 reference and Dryden wind equals `p3_mission(…, mode 'truth')` 1 Hz log (≤ 1e-9);
(c) e0 mode: 10 s equals `p3_mission(…, mode 'e0')` `p_e0` log (≤ 1e-9) when the wind is Dryden (no segment);
(d) a scripted short mission (shortened `t_loss`, `Tfwd`, one loop) reaches every phase in order; (e) the fallback
path with a test edge shift (as `wpn_simulate.m:1934-1936`, TEST ONLY); (f) `p3n_params` values equal the 2D cells.

## 6. Item L — logging and export (no flyer dependence)

Result struct per CLAUDE.md rule 7: `t, x_true, x_hat, P_diag, events, params, seed` plus `env` in the **2D layout
with the flyer at bank index j = 1** (rows `2j+(1:2)` of `ev`, `3j+(1:3)` of `Pp`, row `j+1` of `e`, `kd` rows
`2j+(1:2)`; row 0 (2D's E0) = NaN), so `oc_nees.m` runs unchanged. 1 Hz from the start: `t` (s after the first
loss), `ev` (N, E error), `Pp` ([NN NE EE]), `e` (|horizontal error|), `d` (distance from the first-loss point),
`pt` (true position), plus 3D fields `ez` (D error), `Pz` ([DD ND ED]), `tilt`, `wind_hat` (3), `kd` (3),
`frac_sat`, `frac_clamp`; per flight `e1cal`, `e2law`, `e2law_v` (Q1), `dn0`, `ram0`, `gust0`, `akf`, events
`t_loss, t_det, t_regain, fallback, t_f8, n_loops, t_cal, t_entry`.

Files (new): `experiments/p3d/p3n_log.m` (`L = p3n_log(L, S, C)`), `experiments/p3d/p3n_export.m`
(`n = p3n_export(od, fout, Wv, prefix)`): one row per (segment, flyer) with **the column set and order of
`ap_export.m:50-62`** (L / cen, own-bound stop `ds`/`dg` on the scale grid 0.5:0.1:4, `nees60`, `dref`) followed by
3D columns `alt_err`, `nees3_60`, `frac_sat`, `frac_clamp`, `law_v_sig`, `law_v_T`, `law_v_q`. `ap_export`'s
helpers (`lfin`, `stoprule`, `dentry`) are local functions, so they are copied; ArduPilot's dead-reckoning
failsafe (decision layer, 2026-12-05) needs only `t` and the entry time, already logged.
Tests (`tests/test_p3n_log.m`): (a) a planted env (known error and covariance paths) gives hand-computed L20,
cen20, ds/dg at c = 1 and 2, nees60; (b) `oc_nees(env, 1, …)` on a 3D log equals a direct computation;
(c) **truth isolation**: `estimator/e3x_*.m`, `e3g_*.m`, `akf3_*.m`, `e3p_*.m` contain none of the truth names
(`xt`, `x_true`, `truth`, `S.x(`, `wind_true`) — static grep of the file texts.

## 7. Items that depend on the flyers

### P — noise awareness (E1G_PRE) for e3x (needed by OURS e2cm, frozen)
`estimator/e3g_pre.m` — `[E, em] = e3g_pre(E, acc, em)`: calls `e1g_pre(E, acc(1:2))` unchanged with
`E.oc.Ram = diag([em.R_acc0; em.R_head])`, then `em.R_acc = diag(ob.Ram(1:2, 1:2))`. z: e3x does not fuse the
z accelerometer as a measurement (it drives the vertical channel, `e3_dyn.m:19`), so no R to adapt; the z
vibration's effect on the vertical process noise is reported, not adapted (stated limitation; GIẢ THUYẾT that it is
small at fixed altitude with baro and GNSS height). Test: with `noise_adapt` false R is unchanged; on white
synthetic noise of known variance the excess converges as in `tests/test_e1g.m`.

### Q — E2 law and E1G_POST in 3D (needed by OURS e2cm and its ablation e0cm)
`estimator/e3g_post.m` — `[E, em] = e3g_post(E, x, acc, zv, k, k_loss, ge, dt, em)`: the subset of `e1g_post.m`
that the candidate 3D flyers use: block means, GNSS-velocity samples, the calibration window (`cal_post`, `cal_all`),
`e2`, `e2_obs`, `e2_apply`, `e2_remake`, `cal_method 'sm'` / old fit, `gust_update`, `wfit` (E1h only); the
2D-only stage switches (oracles, `e1k`, `e1j`, rehearsals, `cal_sig_set`, BR) are **not** ported. The 2D indices
(`e1g_post.m:31,81-82,89-92,117,122,161,175-181`: heading `x(7)`, mean wind `x(13:14)`, gust `x(15:16)`, bias
`x(8:9)`, kd `x(22:23)`, `oc.Qd`) map to e3x: R̂ from the quaternion, `wbar` nominal 17:18, gust 19:21, `ba` 11:13,
kd 29:31, and the law writes `em.sig_h, tau_h, q_wbar` (and the vertical slots, Q1) instead of `oc.Qd`.
`estimator/e3_air_velocity.m` — `va = e3_air_velocity(f2, dm, m, kd, vbz, va0, nw)`: the body x, y air velocity of
the measured x, y specific force with `|vb| = sqrt(|va|² + vbz²)`, `vbz` = the filter's own body-z airspeed; Newton
Jacobian `J = D1k + D2k(s I + va vaᵀ / s)`, s = |vb|. Observed horizontal wind
`w_h = zv(1:2) - (R̂ [va; vbz])(1:2)`. Reused unchanged: `e2_wind_law.m`, `e1h_wind.m`, `gauss_markov_coeffs`.
Vertical law: `estimator/e3_wind_law_v.m` calls `e2_wind_law(t, [wz; wz], g)` (the duplicated row makes its
two-axis average `/4` the one-axis half structure function exactly; arithmetic, test below). **Its input is open
(Q1).**
Tests: (a) `e3_air_velocity` with `vbz = 0` equals `e2_air_velocity` (≤ 1e-10); recovers a planted 3D airspeed;
(b) `e3_wind_law_v` equals a direct one-axis half structure-function fit; (c) at zero tilt and zero vertical speed,
`e3g_post`'s horizontal samples equal `e1g_post`'s on the same synthetic block data (≤ 1e-10); (d) a law update
changes `em` and the next step's Q (check U3 of the draft); (e) nothing is accumulated from `k_loss` on.

### C — drag calibration in 3D (every flyer)
`estimator/e3_dragfit_sm.m` and `estimator/e3_dragfit.m`: copies of `e1g_dragfit_sm.m` / `e1g_dragfit.m` whose
per-fix rotation `R(psi)ᵀ` (`e1g_dragfit_sm.m:241-243,285`) is replaced by the filter's R̂ at the fix:
`v_j = R̂_j(1:2, 1:2)ᵀ (u_j(1:2) - w_blk) + R̂_j(3, 1:2)ᵀ u_j(3)` (the vertical wind taken as 0 in the fit, stated),
with the Jacobian `∂v/∂w = -R̂_j(1:2, 1:2)ᵀ` (J-C1). Signatures as the originals with `PSI` (1 × n) replaced by
`RB` (3 × 3 × n) and `U` 3 × n. Form choice, holdout, `sig_rel`, CF options unchanged.
Tests: **U2** with `RB = Rz(psi)` and `U(3, :) = 0` both equal the originals on the planted data of
`tests/test_e1g_dragfit_sm.m` / `test_e1g_dragfit.m` (≤ 1e-10); on synthetic tilted data (tilt 10–25°) with a known
L / Q / M law they recover c within 5 % and choose the right form; J-C1 vs central differences ≤ 1e-6.

### A — IAE-R, IAE-R(s), VB, VB(s) on e3x (competitors; their readings and memory from RN)
`estimator/akf3_step.m` — `[x, P, A, info] = akf3_step(x, P, gyro, acc, head, zb, zg, em, A)`: e3x prediction,
then sequential groups, each with its adaptive block: **am** (acc x, y + heading: 3 rows, as 2D), **baro** (1 row,
its own group, decision 2026-12-04 #5), **GNSS** (3 rows; 2D had 2). `estimator/akf3_init.m`
(`A = akf3_init(s, Ram, Rb, Rg, nx)`). The update kernels `group_update`, `win_push`, `kf_update` are local
functions of `akf_ekf_step.m:105-169`, so they are copied into `estimator/akf3_group_update.m` (one file, the three
as one public function with a mode switch); settings from `akf_params.m` unchanged (N 20, T 20 s, VB ρ, 2
iterations). The base is e3x (PROJECT_MAP §1: competitors on the same base filter, E0-std) — Q2.
Tests (port of `tests/test_akf.m`): **K** adaptation off (window not full) equals `e3x_step` (≤ 1e-10); window
means and the VB fixed point on a planted residual series; group order invariance of the non-adaptive update
(sequential = batch, ≤ 1e-10).

### H — E1h (and E1hqw10) — only if the flyer list keeps it (Q4)
Settings only: `wfit` in `e3g_post` (`e1h_wind` unchanged), q × 10 → `em.q_wbar × 10`. Test: as Q (c)–(d).

### e0p — the PX4 EKF2-class baseline (decision 2026-12-04 #6)
Two steps. **e0p-0 (Nghiên cứu, no code):** a spec sheet `analysis/staged/env/E0P_spec.md` read from the PX4
source / documentation of **one named release** (chosen by that department; `EK_audit.md` read `main` at 70c74cb):
states, process noises, every fusion used here (GNSS position and velocity, barometer, heading or 3-axis
magnetometer, drag specific force with BCOEF / MCOEF), innovation gates, defaults, what happens after
`EKF2_NOAID_TOUT`, each value with file and line. Known from `EK_audit.md` (repo source): drag fusion off by default,
`EKF2_DRAG_NOISE` 2.5 (m/s²)², `BCOEF_X/Y` 100, `MCOEF` 0.15, `WIND_NSD` 0.05 random walk with **no gust state**.
**e0p-1 (code, after the spec):** `estimator/e3p_index.m`, `e3p_model.m`, `e3p_step.m`, `e3p_init.m`; the drag
law from item C (as PX4's tuning from a log); its own Jacobians derived symbolically (`analysis/s5_e3p_jac.m`) from the spec's models (J-P1
drag observation, J-P2 the others). Tests: Jacobians vs central differences ≤ 1e-4; a static hover replay keeps
NEES within the spec's gates; each default equals the spec (a table test). Effort cannot be fixed before the spec
(Section 8).

### Not ticketed now (listed so nothing is lost)
- **R, E1hd rehearsals:** not in the 2026-12-05 3D set; PLAN_v5 §5 keeps E1h / E1hd as ablations. The draft's plan
  (copy `reh_*`, `wpn_simulate.m:3199-3468`) holds if it is asked for (Q4).
- **G, the outage-replay Q tuner** (decision 2026-12-05): a new flyer; its design needs the RN result and the
  director's go (Q5). Its check from the draft (`S5_port_plan_draft.md:135-140`) is kept as a requirement.
- **O, the C0 oracles** (PLAN_v5 revision 2026-12-13: perfect at the loss; knowing the future wind): mission-side
  file `experiments/p3d/p3n_oracle.m` writing truth into the flyer at the final-pass loss / every step, off by
  default, `assert`-refused in judged sets, as 2D `e2oi` / `e2of` (`wpn_simulate.m:2999-3012`); its stage comes
  after RN with its own criteria (Q5).

## 8. Order of work and effort

Effort in working sessions (GIẢ THUYẾT: the draft's estimates, `S5_port_plan_draft.md:35-45`, adjusted for the
changes above; not measured).

| tier | item | depends on | effort | staged check (criteria committed first, `S5_criteria.md`) |
|---|---|---|---|---|
| 1 | W | – | 0.5 | W1 horizontal = 2D sample (≤ 1e-12); W2 flyable set = `s3_segments.csv` |
| 1 | S | W (table) | 1 | S1 draws (B3 identical), zone rule, vib3, tdb2a |
| 1 | E | – | 1.5 | J (≤ 1e-4), E (≤ 1e-10 vs E0-3D), I, Q |
| 1 | M | W, S, E | 3 | A (truth / e0 refactor ≤ 1e-9), phases, fallback |
| 1 | L | M | 1 | planted export, oc_nees, truth isolation |
| 1∥ | e0p-0 spec | – | 1 (Nghiên cứu) | spec reviewed by Kiểm định |
| 2 | P | E | 0.2 | U-P |
| 2 | Q (horizontal) | E, P | 1.5 | U1, U3, (a)–(e) |
| 2 | C | E | 1.5 | U2, J-C1 |
| 2 | Q (vertical) | Q1 answered | 0.5–2 | depends on Q1 |
| 3 | A | E, P, C | 1 | K |
| 3 | e0p-1 | e0p-0, C | 2–4 (GIẢ THUYẾT, set after the spec) | Jacobians, defaults table |
| 3 | H | Q, Q4 | 0.3 | as Q |
| – | pilot 5f / smoke 5g | all chosen flyers | 1 + run time | as draft 5f / 5g, on GitHub (skill `gh-sim`) |

Tier 1 is independent of RN. Tier 2 serves OURS (e2cm, frozen in RN rev. 7) and its LAW ablation e0cm, which fly
whatever RN gives. Tier 3 waits for RN's choice of readings / memory / q (the 3D competitor *set* is fixed by
2026-12-05; e0p-0 can start now). Total ≈ 15–19 sessions (GIẢ THUYẾT).

Seeds (proposal, Q6): the Octave unit tests use their own RNG seeds (no flight). Mechanics flights (5f / 5g, on
GitHub) on the **15 interim RN segments** (`rn_pre_seeds.m`: their W 20 numbers are already seen and they are out of
every RN gate, RN rev. 12), with each segment's own seed so 3D / 2D can be paired. Non-segment checks: a new dev block
92801–92850, purpose written in `S5_criteria.md` before use (no use of 928xx other than 92800 found, grep 2026-12-13).

## 9. Corrections to the draft's references (re-checked 2026-12-13)

| draft says | actual |
|---|---|
| `e3_drag.m:298-308` | `e3_drag.m:1-17` (file has 17 lines; quadratic law at :5-9, Ab :10-14, Fkd :15) |
| `e3_ekf_step.m:165` (R_acc), `:137-153` (Q) | `e3_ekf_step.m:48` and `:20-36` (99 lines) |
| `e3_dyn.m:234-245`, `e3_meas.m:271-284` | `e3_dyn.m:21-29`, `e3_meas.m:14-23` |
| `env_run.m:176-178` (tdb2a) | `env_run.m:216-219`; the draw formula `wpn_simulate.m:399-403` |
| `wpn_simulate.m:1009-1014` (GNSS velocity) | `:207-212` (draw), `:1025-1031` (sample) |
| `:391` (detection) | `:392` |
| `relearn_mission` `:1729-1978` | `relearn_mission` `:1895-2000`, `relearn_leg` `:2002-2177` |
| `mis_check :2136-2200`, `mis_ref :2219-2266` | `:2335-2399`, `:2418-2479` |
| `reh_* :2858-3126`, application `:1203-1249`, members `:2790-2810` | `reh_* :3199-3468`; `env_member :2743-3197` (E2 family `:2819-3083`, competitors `:3084-3164`) |
| `akf_ekf_step.m:105-164` | `:105-169` |
| "`data/vib_real.csv` has only ax, ay" (z vibration missing) | done since 2026-12-04: `data/vib_real3.csv` (ax, ay, az; `README_vib.md:31-39`) |

## 10. Questions for the director (not chosen here)

- **Q1 — vertical half of E2 (decision 2026-12-04 #4, "own σ, T, q per direction").** (a) e3x has no vertical mean
  wind state (`e3_index.m:9`); a q per direction needs one. The design adds an inert slot (error state 39); who uses
  it (E2 only, or every e3x flyer, and with what nominal q for e0cm and the competitors) is a modelling choice.
  (b) E2 v2 learns from the *observed* wind (GNSS velocity minus the drag-model air velocity). e3x takes the vertical
  specific force from the accelerometer z (`e3_dyn.m:19`) and models no thrust, so the body-z air velocity is not
  observed: the "observed" vertical wind reduces to the filter's own vertical estimate. GIẢ THUYẾT: that estimate is
  weakly observable (in H the vertical wind enters only through tilt and the body-z airspeed, `e3_meas.m:15-20` with
  `e3_drag.m:11`) and its law may mirror the prior. Options: (i) the vertical law from the filter's own vertical
  estimate (as E2 v1, which failed S3 G1 horizontally); (ii) a thrust model from the motor commands (new model
  inside the filter: PLAN_v5 §4.2 "one mechanism", user decision); (iii) keep the decision and report the vertical
  law's identifiability as a finding through its ablation. Proposed first step (no flight, seconds in Octave): an
  observability-Gramian check of `wbar_z` / gust z vs the horizontal ones along trimmed hover in 5 and 12 m/s wind,
  criteria committed first.
- **Q2 — base of IAE / VB in 3D:** e3x (PROJECT_MAP §1 "on the same base filter (E0-std)"; designed so) or the
  EKF2-class e0p (2D's competitors sat on 2D e0p, `wpn_simulate.m:3131-3135`).
- **Q3 — e0p sensors:** PX4 EKF2 can fuse the GNSS velocity and a 3-axis magnetometer; the E0 family fuses neither
  (`wpn_simulate.m:66-68`; B3b heading sensor). "As published" suggests e0p fuses what EKF2 fuses with the shared
  sensor set (`p3_mag.m` exists); confirm, it changes what the competitor sees.
- **Q4 — H (E1h, E1hqw10) and R (E1hd):** build only if the 3D flyer list keeps them.
- **Q5 — G (outage-replay tuner) and O (C0 oracles):** design after RN, each with its own criteria; confirm order.
- **Q6 — seeds:** interim RN segments for 5f / 5g and block 92801–92850 for non-segment checks (register in
  `decisions.md`).
- **Q8 — z vibration group:** z follows the vehicle drawn by the horizontal group (no separate z group;
  `README_vib.md:39` leaves the z groups to the S5 criteria).
- **Q9 — wind alignment:** 2D's per-substep linear interpolation replaces B3e's hold (makes W1 exact); B3 results
  are untouched (new files).
- **Q11 — final-pass length:** `NM_criteria.md:32` says the pass runs to the 300 s horizon, but the 2D RN code
  flies 600 s (`env_run.m:52` `M0.horizon = 600` → `opt.mission` `env_run.m:303` → `C.mis.k_hor`
  `wpn_simulate.m:555` → `mis_branch` `:2309`; `c.horizon` is set only for smoke runs, `env_run.m:136-137`). W 20 / 50
  L\* are far shorter than either, but censoring and run time (S6) depend on it. Which one does 3D use?
- **Q10 — the mission outcome of C1** ("back in GNSS before a violation", PLAN_v5 §7) needs a flown turn-back; RN
  rev. 12 judges the own-bound stop offline from the straight pass, so M builds only the straight pass. Confirm.

## 11. Director's answers (2026-12-13)

- **Q1 (vertical E2 law):** first the no-flight observability-Gramian check the design proposes (ticket after T-E). Until it reports, the vertical law is not built. Option (ii), a thrust model, is a user decision and is not taken.
- **Q2:** IAE/VB sit on e3x (same base filter as OURS, PROJECT_MAP §1).
- **Q3:** e0p fuses what PX4 EKF2 fuses in the named release (GNSS velocity, 3-axis magnetometer). Giving the competitor more data is the conservative side; T-e0p0 writes it down from the source.
- **Q4:** H and R are not built unless RN's result keeps them.
- **Q5:** confirmed: G and the C0 oracles come after RN, criteria first.
- **Q6:** confirmed: 15 interim RN segments for 5f/5g (they are out of the RN gates); new dev block 92801–92850 for non-segment checks, purpose: S5 unit and mechanics checks only (checked unused, `git grep`).
- **Q8, Q9, Q10:** confirmed as designed.
- **Q11 (final-pass length):** bug L6. The 3D port flies the same 600 s as the 2D RN code now running, so 2D and 3D stay comparable; NM_criteria's 300 s is the text to correct. At W 20 / W 50 every flyer violates well before 300 s, so no judged number depends on it (GIẢ THUYẾT, checked on RN's tables when they arrive).

### Review of T-W / T-S (head of Engineering, 2026-12-13): director's decisions

- **Truth isolation (review b):** the estimator side must not receive the full `n3`. `e3x_model` (and every flyer) takes `n3.e3x` only, so `n3.truth_drag` cannot reach it by construction; T-L's grep list also gets `truth_drag`. Done as part of FIX-2b after T-P commits.
- **2D/3D pairing (review c):** same seed means the same wind segment only; truth drag share, vibration vehicle and offset are drawn from stream seed+700000 in 3D and differ from 2D. S5 criteria (T-K0) must not assume equal draws.
- FIX-1 (tests for findings 1–6) now; FIX-2 (nits 7–9, lib_sigma merge) after T-P commits, since both touch `config/p3n_params.m`.
- **T-M decisions (2026-12-13):** pre-loss path = 2D NM (no figure-eight, see Section 5 step 1). Like 2D, a flight ends once the flyer's horizontal error exceeds `e_stop` = 1000 m (`g3d_cells.m:30`, `wpn_simulate.m:1568,1709`; 3D has no E0 shadow row, so only the flyer is tested), and the final pass asserts it fits the drawn noise (`wpn_simulate.m:2160`); T_extra 1000 s as `nm_cells.m:34`, so a late t_loss can overrun in 3D exactly as in 2D (logged as a bug by the director).
