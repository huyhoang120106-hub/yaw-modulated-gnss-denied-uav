function n3 = p3n_params(p, p3)
%P3N_PARAMS Settings of stage S5 (the 3D port of the NM mission and flyers): sensor and truth-drag part.
%   n3 = P3N_PARAMS(p, p3), p = the WORST-case params of P3_RUN (wpn_sk8px4), p3 = P3_SK8PX4(...).
%   Design: analysis/staged/env/S5_design.md Sections 0, 3. Every value carries one class tag
%   (checks/p3_param_classes.m): SOURCE / STATE / RANGE / NUMERIC / CHECK. The mission part (item M) is
%   added by its own ticket. Nothing here is read from the truth.
nw = wpn_params(p);                % SOURCE: the 2D settings (GNSS velocity range), reused so the two cannot drift

% --- random draws (S5_design.md Section 0) -------------------------------------------------------
n3.stream_offset = 700000;          % [-] NUMERIC: seed offset of the S5 stream; no RAND_STREAM(seed + 700000) existed (grep 2026-12-13), B3 streams use seed, +500000, +600000
n3.stream_offset_b3b = 500000;    % [-] NUMERIC: seed offset of the B3b second stream (estimator draws, heading noise), as p3_mission.m:80; kept for the E0-3D family

% --- truth drag per seed (tdb2a in 3D; env_run.m:216-219, wpn_simulate.m:399-403) --------------------
n3.truth_drag.case = 'tdb2a';       % [-] NUMERIC: truth drag law, 'tdb2a' (share drawn per seed) or 'L' (CB linear fit, S7 sensitivity case)
n3.truth_drag.range = [0.68 0.98];  % [-] RANGE: B2a D5 IQR of the linear share at V_ref, x axis (analysis/staged/B2a.md); y = x draw, z = y (no vertical data)
n3.truth_drag.V_ref = 10;           % [m/s] SOURCE: B2a D5 airspeed (analysis/staged/B2a.md), as e1_ranges.m G.V_ref
n3.truth_drag.linear_D1 = p.drag.linear_fit.D1;   % [N s/m] SOURCE: CB Sec. IV-B linear fit, case 'L' (p3_run.m)

% --- GNSS velocity (Doppler), drawn per flight ----------------------------------------------------
n3.gnss_vel.sigma_range = nw.gnss_vel.sigma_range;   % [m/s] RANGE: per-axis std, [UBX] 0.05 m/s read as circular or per-axis figure (wpn_params.m:123)
n3.gnss_vel.vert = p3.gnss.vert;    % [-] RANGE: vertical / horizontal ratio, taken as the position's (the receiver data sheet gives no vertical velocity figure; GIẢ THUYẾT)

% --- real vibration (data/vib_real3.csv; README_vib.md) --------------------------------------------
n3.vib.file = 'vib_real3.csv';      % [-] SOURCE: data/vib_real3.csv, 12 healthy vehicles of RV2, ax, ay, az high-passed (README_vib.md)
n3.vib.lim = [0.6 1.3];             % [m/s^2] CHECK: group bounds of the horizontal per-sample sigma (low < 0.6 <= mid < 1.3 <= high), as env_run.m:235
n3.vib.n_cols = 4;                  % [-] NUMERIC: columns of the file (vehicle, ax, ay, az)

% --- measured wind segment (item W; data/s3_wind.mat) ----------------------------------------------
n3.wind.cm_per_m = 100;             % [cm/s per m/s] SOURCE: unit of data/s3_wind.mat segs_cms (int16 cm/s; analysis/staged/env/S5_design.md Section 2)
n3.wind.n_hold = 2;                 % [samples] NUMERIC: samples read past the flight window by the linear interpolation, held at the last value (as wpn_simulate.m:348-353)

% --- e3x defaults: every extension off, so e3x equals E0-3D (item E; S5_design.md Section 4) ----------
n3.e3x.jac_floor = 1e-9;            % [m/s] NUMERIC: |v_b| below which the drag Jacobian drops the quadratic part (as e3_drag.m:10)
n3.e3x.kd_meas = 'schmidt';         % [-] NUMERIC: drag-scale channel, 'schmidt' (E0-3D) or 'inflate' (stage KM; e2cm, e0cm set it in their flyer configuration)
n3.e3x.d0 = zeros(3, 1);            % [N] NUMERIC: constant drag term of the estimator's nominal law; E0-3D has none (flyer configurations set it)
n3.e3x.D1 = zeros(3);               % [N s/m] NUMERIC: linear drag matrix of the estimator's nominal law; E0-3D has none (flyer configurations set it)
n3.e3x.q_wz = 0;                    % [m/s/sqrt(s)] NUMERIC: random-walk density of the vertical mean wind, state 39; inert by default, its use waits for Q1 (S5_design.md Section 11)
n3.e3x.sig0_wz = 0;                 % [m/s] NUMERIC: prior std of the vertical mean wind, state 39; inert by default (Q1)
n3.e3x.init_trim_iter = 5;          % [-] NUMERIC: wind / trim fixed-point iterations of the initial state (as e3_init.m:11)
n3.e3x.init_inv_iter = 20;          % [-] NUMERIC: Newton iterations of the drag inverse of the initial state (as e3_init.m:12)

% --- the NM mission (item M; S5_design.md Section 5, ticket T-M): the values of the 2D cells, so the two cannot drift ---
n3.mis.back = 25;                   % [m] SOURCE: nm_cells.m:21 relearn.back, stop before the learned edge
n3.mis.Tfwd = 150;                  % [s] SOURCE: nm_cells.m:22 relearn.Tfwd, back leg time
n3.mis.cal_tail = 10;               % [s] SOURCE: nm_cells.m:22 relearn.cal_tail, calibration window tail after the speed-up
n3.mis.ret_max = 120;               % [s] SOURCE: nm_cells.m:22 relearn.ret_max, fallback: on back at most this long until the fixes return
n3.mis.ret_settle = 2;              % [s] SOURCE: nm_cells.m:23 relearn.ret_settle, re-anchor this long after the regain
n3.mis.until_regain = true;         % [-] SOURCE: nm_cells.m:22 relearn.until_regain, the fallback is on
n3.mis.tol = 0.3;                   % [m/s] SOURCE: nm_cells.m:21 relearn.tol, settling tolerance of the wind estimate at the loop ends
n3.mis.loops = [4 4];               % [-] SOURCE: s3_cells.m:105 relearn.loops, RN revision 8: every flyer flies 4 figure-eight loops
n3.mis.reenter_max = 30;            % [s] SOURCE: env_run.m:53 M0.reenter_max, time allowed to reach the edge after the speed-up
n3.mis.horizon = 600;               % [s] CHECK: final pass length, the 2D RN code flies 600 s (env_run.m:52); NM_criteria.md:32 says 300 s (bug L6, decision Q11)
n3.mis.rev_factor = 2;              % [-] SOURCE: wpn_simulate.m:545 C.mis.T_rev = 2 T_ramp, speed reversal time in ramp times
n3.mis.T_extra = 1000;              % [s] SOURCE: nm_cells.m:34 t.T_extra, noise and wind drawn beyond the latest loss time
n3.mis.pre_fig8 = false;            % [-] CHECK: no pre-loss figure-eight, as the 2D NM mission RN flies (env_run.m:119-121 no_fig8; director 2026-12-13); true gives the B3 path of P3_MISSION_REF
n3.mis.ours.f8_amp = 60;            % [m] SOURCE: s3_cells.m:100 relearn.f8_amp of e2cm, figure-eight half width on our path
n3.mis.ours.f8_yaw = true;          % [-] SOURCE: s3_cells.m:95 relearn.f8_yaw of e2cm, heading changes in the calibration figure-eight
n3.mis.ours.cal_all = true;         % [-] SOURCE: s3_cells.m:98 relearn.cal_all of e2cm, calibrate on all loops
n3.mis.nom_speed = nw.test_speed;   % [m/s] SOURCE: wpn_params test_speed, the nominal wind speed the filters are given (as the 2D runs on measured wind)
n3.mis.nom_dir = nw.test_dir;       % [rad] SOURCE: wpn_params test_dir, direction of the nominal wind
n3.mis.nom_sigma = nw.test_sigma;   % [m/s] SOURCE: wpn_params test_sigma, the nominal gust sigma the filters are given
n3.mis.e_stop = 1000;               % [m] SOURCE: g3d_cells.m:30 e_stop (PLAN_ENV stop): the flight ends once the flyer's horizontal error exceeds it (wpn_simulate.m:1568, 1709; 2D also requires its E0 shadow beyond it, 3D has no shadow)

% --- 3-axis magnetometer output zm for the PX4 baseline e0p (ticket T-S2; E0P_spec.md Section 14 Q-4, Q-10) -----------
n3.mag.rate = p3.mag.rate;          % [Hz] SOURCE: [IST] IST8310 maximum output data rate 200 Hz (p3.mag.rate), the simulator's mag rate (decision Q-10); must divide the IMU rate
n3.mag.noise_range = [0 0.3];       % [uT] RANGE: per-axis white noise std before quantisation, drawn per flight (u_mag). The IST8310 data sheet v1.5 Sec. 4.4 gives no noise density (analysis/p3d_step1.md:53), so no sourced value exists in the repo: lower end 0 = the existing p3_mag (quantisation only), upper end one LSB (p3.mag.lsb, 0.3 uT); GIẢ THUYẾT that the true RMS noise lies inside
end
