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

% --- the final pass flown at its own speed (stage SPEED, user 2026-12-24; SPEED_criteria.md): read only by the flyers '<base>_v05' ... '_v14', '_va' ---
n3.pass.grid = [5 8 11 14];         % [m/s] SOURCE: lower end PX4 MPC_XY_CRUISE default 5 (mp.v), upper end the platform's airspeed at the 45 deg tilt limit, 14.7 -> 14 (decisions.md 2026-11-01); equal steps between
n3.pass.W = [20 50];                % [m] CHECK: corridor widths the choice is made for, as the export; '_va' flies the choice of the first (+-10 m, the main result)
n3.pass.k_gust = 1.645;             % [-] SOURCE: standard normal, one-sided 95 % quantile: the chosen speed can be held in 95 % of the gusts of the flyer's own gust sigma
n3.pass.chi2_95 = 5.991;            % [-] SOURCE: chi-square, 2 degrees of freedom, 95 % quantile, the own stop bound (P3N_EXPORT_PARAMS)
n3.pass.T_max = 120;                % [s] NUMERIC: longest outage rolled forward by the plan
n3.pass.dt_check = 0.1;             % [s] NUMERIC: the plan's bound is compared with W/2 this often
n3.pass.tilt_max = pi/4;            % [rad] SOURCE: PX4 MPC_TILTMAX_AIR default 45 deg (as the controller, P3_MISSION_PARAMS)
n3.pass.sig_nom = nw.test_sigma;    % [m/s] SOURCE: wpn_params test_sigma, the nominal gust sigma: the PX4 port has no gust model of its own
n3.pass.err_max = 2;                % [m] SOURCE: PX4 v1.15.4 MPC_XY_ERR_MAX default (multicopter_autonomous_params.c:133): the reference waits for a drone that falls behind (PositionSmoothing.cpp:277-293)
n3.pass.delay = 1;                  % [s] NUMERIC: the decision, this long after the calibration window's end, so the calibrated drag and the law of that window are in the filter
n3.pass.horizon = 300;              % [s] CHECK: length of the final pass (the 5 m/s mission flies 600 s); at 5 m/s the median distance to 25 m of error is reached within 100 s on the dev segments (run fc)

% --- 3-axis magnetometer output zm for the PX4 baseline e0p (ticket T-S2; E0P_spec.md Section 14 Q-4, Q-10) -----------
n3.mag.rate = p3.mag.rate;          % [Hz] SOURCE: [IST] IST8310 maximum output data rate 200 Hz (p3.mag.rate), the simulator's mag rate (decision Q-10); must divide the IMU rate
n3.mag.noise_range = [0 0.3];       % [uT] RANGE: per-axis white noise std before quantisation, drawn per flight (u_mag). The IST8310 data sheet v1.5 Sec. 4.4 gives no noise density (analysis/p3d_step1.md:53), so no sourced value exists in the repo: lower end 0 = the existing p3_mag (quantisation only), upper end one LSB (p3.mag.lsb, 0.3 uT); GIẢ THUYẾT that the true RMS noise lies inside

% --- the PX4 EKF2 v1.15.4-class baseline e0p (ticket T-e0p1; analysis/staged/env/E0P_spec.md, director answers Section 14) ---------------
n3.e3p.predict_us = 10000;          % [us] SOURCE: EKF2_PREDICT_US module.yaml:17 (spec Sec. 4, 8.1); the filter step is 10 ms, two 200 Hz IMU samples
n3.e3p.gyr_noise = 0.015;           % [rad/s] SOURCE: EKF2_GYR_NOISE module.yaml:219 (spec Sec. 4); a per-step std, not a density
n3.e3p.acc_noise = 0.35;            % [m/s^2] SOURCE: EKF2_ACC_NOISE module.yaml:228 (spec Sec. 4)
n3.e3p.gyr_b_noise = 0.001;         % [rad/s^2] SOURCE: EKF2_GYR_B_NOISE module.yaml:237 (spec Sec. 4); variance added per step (dt sigma)^2
n3.e3p.acc_b_noise = 0.003;         % [m/s^3] SOURCE: EKF2_ACC_B_NOISE module.yaml:246 (spec Sec. 4; common.h 0.01 is overwritten)
n3.e3p.mag_e_noise = 0.001;         % [gauss/s] SOURCE: EKF2_MAG_E_NOISE module.yaml:264 (spec Sec. 4)
n3.e3p.mag_b_noise = 0.0001;        % [gauss/s] SOURCE: EKF2_MAG_B_NOISE module.yaml:255 (spec Sec. 4)
n3.e3p.wind_nsd = 0.05;             % [m/s^2/sqrt(Hz)] SOURCE: EKF2_WIND_NSD module.yaml:275 (spec Sec. 4; common.h 0.01 is overwritten)
n3.e3p.wind_nsd_scale = 0.5;        % [-] SOURCE: common.h:281 wind NSD scaling with the filtered climb rate (spec Sec. 4, 8.3)
n3.e3p.wind_sig0 = 1;               % [m/s] SOURCE: common.h:279 initial wind uncertainty (spec Sec. 3, 8.3)
n3.e3p.tilt_sig0 = 0.1;             % [rad] SOURCE: common.h:287 initial_tilt_err (spec Sec. 3, 8.3)
n3.e3p.gyro_bias_sig0 = 0.1;        % [rad/s] SOURCE: common.h:285 switch_on_gyro_bias (spec Sec. 3, 8.3)
n3.e3p.accel_bias_sig0 = 0.2;       % [m/s^2] SOURCE: common.h:286 switch_on_accel_bias (spec Sec. 3, 8.3)
n3.e3p.gyr_b_lim = 0.15;            % [rad/s] SOURCE: EKF2_GYR_B_LIM module.yaml:1229 (spec Sec. 3)
n3.e3p.acc_b_lim = 0.8;             % [m/s^2] SOURCE: EKF2_ABL_LIM module.yaml:1179, the parameter's maximum (range 0-0.8, default 0.4); L25, user 2026-12-14: the truth accel bias spans +-0.785 m/s^2 (no pre-flight calibration), past the 0.4 default
n3.e3p.mag_i_lim = 1;               % [gauss] SOURCE: limit on the earth field state, ekf_helper.cpp:564-570 (spec Sec. 3)
n3.e3p.mag_b_lim = 0.5;             % [gauss] SOURCE: getMagBiasLimit ekf.h:337 (spec Sec. 3)
n3.e3p.wind_lim = 100;              % [m/s] SOURCE: limit on the wind state, ekf_helper.cpp:572-576 (spec Sec. 3)
n3.e3p.noaid_noise = 10;            % [m] SOURCE: EKF2_NOAID_NOISE module.yaml:302 (spec Sec. 5 row P)
n3.e3p.noaid_tout = 5;              % [s] SOURCE: EKF2_NOAID_TOUT module.yaml:589 (spec Sec. 7); only a validity flag, not used for decisions (Q-6)
n3.e3p.gps_v_noise = 0.3;           % [m/s] SOURCE: EKF2_GPS_V_NOISE module.yaml:284 (spec Sec. 5 row V; common.h 0.5 is overwritten)
n3.e3p.gps_p_noise = 0.5;           % [m] SOURCE: EKF2_GPS_P_NOISE module.yaml:293 (spec Sec. 5 row P)
n3.e3p.gps_v_gate = 5;              % [sigma] SOURCE: EKF2_GPS_V_GATE module.yaml:480 (spec Sec. 5 row V)
n3.e3p.gps_p_gate = 5;              % [sigma] SOURCE: EKF2_GPS_P_GATE module.yaml:470 (spec Sec. 5 row P)
n3.e3p.vz_factor = 1.5;             % [-] SOURCE: vertical GNSS velocity noise factor, covariance.cpp:58-64, velocity_fusion.cpp:55-80 (spec Sec. 5 row V)
n3.e3p.baro_noise = 3.5;            % [m] SOURCE: EKF2_BARO_NOISE module.yaml:311 (spec Sec. 5 row B)
n3.e3p.baro_gate = 5;               % [sigma] SOURCE: EKF2_BARO_GATE module.yaml:438 (spec Sec. 5 row B)
n3.e3p.mag_noise = 0.05;            % [gauss] SOURCE: EKF2_MAG_NOISE module.yaml:329 (spec Sec. 5 row M); R = max(this, 0.01)^2
n3.e3p.mag_gate = 3;                % [sigma] SOURCE: EKF2_MAG_GATE module.yaml:378 (spec Sec. 5 row M)
n3.e3p.head_noise = 0.3;            % [rad] SOURCE: EKF2_HEAD_NOISE module.yaml:320 (spec Sec. 3: initial yaw std)
n3.e3p.hdg_gate = 2.6;              % [sigma] SOURCE: EKF2_HDG_GATE module.yaml:362-371 (v1.15.4), yaw_fusion.cpp gate_sigma = max(this, 1); used by the flyer e0p_def_hd only
n3.e3p.decl_sig = 0.5;              % [rad] SOURCE: declination pseudo-measurement std while no GNSS aiding, mag_fusion.cpp:229-281 (spec Sec. 5 row D)
n3.e3p.drag_noise = 2.5;            % [(m/s^2)^2] SOURCE: EKF2_DRAG_NOISE module.yaml:1048 (spec Sec. 5 row Dr, 6); a variance, R = max(this, 0.5)
n3.e3p.drag_gate = 5;               % [sigma] SOURCE: drag_fusion.cpp:153 fixed gate (spec Sec. 5 row Dr)
n3.e3p.drag_avg = 5;                % [-] SOURCE: raw IMU samples averaged per drag sample, estimator_interface.cpp:453-515 (spec Sec. 5 row Dr)
n3.e3p.drag_ctrl = 0;               % [-] SOURCE: EKF2_DRAG_CTRL module.yaml:1041, the shipped default is off; the judged variant e0p sets 1 in its flyer configuration (Q-2)
n3.e3p.bcoef_def = 100;             % [kg/m^2] SOURCE: EKF2_BCOEF_X / _Y module.yaml:1063,1078 shipped default (spec Sec. 6)
n3.e3p.mcoef_def = 0.15;            % [1/s] SOURCE: EKF2_MCOEF module.yaml:1100 shipped default (spec Sec. 6)
n3.e3p.grav_noise = 1;              % [-] SOURCE: EKF2_GRAV_NOISE module.yaml:687 (spec Sec. 5 row G)
n3.e3p.grav_gate = 0.25;            % [sigma] SOURCE: gravity_fusion.cpp innovation_gate (spec Sec. 5 row G)
n3.e3p.grav_lo = 0.9;               % [g] SOURCE: gravity fusion accelerometer magnitude window, gravity_fusion.cpp:49-122 (spec Sec. 5 row G)
n3.e3p.grav_hi = 1.1;               % [g] SOURCE: gravity fusion accelerometer magnitude window, gravity_fusion.cpp:49-122 (spec Sec. 5 row G)
n3.e3p.reset_timeout_max = 7;       % [s] SOURCE: common.h:470 (spec Sec. 7): GNSS fusion stops after this long without a passing fix
n3.e3p.no_aid_timeout_max = 1;      % [s] SOURCE: common.h:471 (spec Sec. 7)
n3.e3p.hgt_timeout = 1;             % [s] SOURCE: 2 x GNSS_MAX_INTERVAL = 2 x 0.5 s, gnss_height_control.cpp:157-162 (spec Sec. 7): the height reference falls back to the barometer
n3.e3p.bias_gate = 3;               % [sigma] SOURCE: height bias estimator gate, bias_estimator.hpp:103 (spec Sec. 3)
n3.e3p.bias_nsd = 0.13;             % [m/s/sqrt(Hz)] SOURCE: barometer height bias process noise, common.h:293 (spec Sec. 3)
n3.e3p.bias_var_min = 0.0001;       % [m^2] SOURCE: bias_estimator.hpp:93 maximum state variance max(0.01^2, sigma_meas^2): the floor 0.01^2
n3.e3p.gauss_per_uT = 0.01;         % [gauss/uT] SOURCE: 1 gauss = 100 uT (spec Sec. 2); the zm sample of T-S2 is in uT
n3.e3p.rho0 = 1.225;                % [kg/m^3] SOURCE: standard sea-level air density, estimator_interface.h:377 (spec Sec. 6, 9)
n3.e3p.var_q = [1e-09 1];           % [rad^2] SOURCE: covariance.cpp:212-264 variance limits (spec Sec. 3), attitude
n3.e3p.var_vp = [1e-06 1e+06];      % [-] SOURCE: covariance.cpp:212-264 variance limits (spec Sec. 3), velocity and position
n3.e3p.var_b = [1e-09 1];           % [-] SOURCE: covariance.cpp:212-264 variance limits (spec Sec. 3), gyro and accel bias
n3.e3p.var_m = [1e-06 1];           % [gauss^2] SOURCE: covariance.cpp:212-264 variance limits (spec Sec. 3), earth and body field
n3.e3p.var_w = [1e-06 1e+06];       % [(m/s)^2] SOURCE: covariance.cpp:212-264 variance limits (spec Sec. 3), wind
n3.e3p.hacc = p3.gnss.sigma_tot;   % [m] SOURCE: the simulator's own GNSS position std per axis, the receiver accuracy field hacc (director Q-3)
n3.e3p.vacc = p3.gnss.sigma_tot*p3.gnss.vert;   % [m] SOURCE: as hacc, vertical (director Q-3)
n3.e3p.sacc = mean(n3.gnss_vel.sigma_range);   % [m/s] SOURCE: the middle of the per-flight velocity std range, receiver speed accuracy sacc (director Q-3; the per-flight draw itself is truth and is not read)
n3.e3p.mag_B_ned = p3.mag.B_ned;   % [uT] SOURCE: the simulator's field with declination 0, given as the WMM lookup (director Q-4)
n3.e3p.us_per_s = 1e6;               % [us/s] NUMERIC: unit conversion of EKF2_PREDICT_US
n3.e3p.r_floor = 0.01;               % [-] SOURCE: floor 0.01 on every measurement std (spec Sec. 5: max(noise, 0.01)^2), velocity_fusion.cpp:99-116
n3.e3p.drag_noise_min = 0.5;         % [(m/s^2)^2] SOURCE: lower bound of EKF2_DRAG_NOISE (module.yaml:1048 range, spec Sec. 5 row Dr): R = max(EKF2_DRAG_NOISE, 0.5)
n3.e3p.hr_tau = 10;                  % [s] SOURCE: time constant of the filtered vertical speed in the wind noise scaling, ekf.cpp:328-330 (spec Sec. 4)
n3.e3p.req_gps_h = 10;               % [s] SOURCE: EKF2_REQ_GPS_H module.yaml:1241 (spec Sec. 5): GNSS fusion restarts after the fixes were healthy this long
n3.e3p.grav_ctrl = 1;                % [-] SOURCE: EKF2_IMU_CTRL bit 2 gravity fusion, default 7 (spec Sec. 8.1; director Q-7: kept on)
n3.e3p.init_gps_lim = 1;             % [-] NUMERIC: 1 = the filter starts aligned with the GNSS flag on (the replay starts aligned, spec Sec. 5 GNSS quality gate)
n3.e3p.rho_min = 0.1;                % [kg/m^3] SOURCE: rho = max(air density, 0.1) in the drag fusion, drag_fusion.cpp (spec Sec. 6)
end
