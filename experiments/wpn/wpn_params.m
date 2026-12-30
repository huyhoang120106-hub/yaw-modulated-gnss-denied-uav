function n = wpn_params(p)
%WPN_PARAMS Settings of WP-N (learned wind-induced control after GNSS loss, 2D).
%   n = WPN_PARAMS(p), p = params_default(). Criterion fixed before any result in
%   analysis/decision_criterion_wpn.md. Classes as CLAUDE.md (P3_PARAM_CLASSES):
%   SOURCE / STATE / RANGE / NUMERIC / CHECK.
d2r = pi/180;                       % SOURCE: definition of the degree [rad/deg]

% --- seeds and flights ----------------------------------------------------------------------
n.seeds_train = 91001:91100;        % [-] CHECK: criterion, 100 training flights
n.seeds_val = 91501:91520;          % [-] CHECK: criterion, 20 validation flights
n.seeds_test = 92101:92150;         % [-] CHECK: criterion amendment 1, N = 50 held-out test seeds
n.T_train = 300;                    % [s] CHECK: criterion, training / validation flight length
n.loss_train = [150 180];           % [s] CHECK: criterion, training GNSS loss time, uniform, to the end
n.t_loss_range = [120 600];         % [s] SOURCE: user (WP-S), test t_loss uniform, unknown to the vehicle
n.outage = p.outage.duration;       % [s] SOURCE: computed, test flight ends at t_loss + 120 s (params_default)
n.t_eval = [30 60 120];             % [s] SOURCE: user, TSE / NSE / FTE at t_loss + 30, 60, 120 s
n.log_tau = 0:120;                  % [s] CHECK: criterion, 1 s log after t_loss

% --- wind (truth) ----------------------------------------------------------------------------
n.train_speed = [0 8];              % [m/s] CHECK: criterion amendment 1, training mean-wind speed, uniform
n.train_sigma = [0.5 3];            % [m/s] CHECK: criterion, training sigma_u, uniform (PLAN sweep range)
n.train_alt = [10 50];              % [m] CHECK: criterion, training altitude, uniform (PLAN sweep range)
n.test_speed = p.wind.mean_speed;   % [m/s] SOURCE: CB Table III calibration 7.00 (params_default)
n.test_dir = p.wind.mean_dir;       % [rad] SOURCE: criterion amendment 1, params_default direction (as WP-R ... WP-S)
n.test_sigma = p.wind.sigma_u;      % [m/s] SOURCE: computed, params_default sigma_u (PLAN middle of the 0.5-3 range)
n.test_alt = p.wind.altitude;       % [m] SOURCE: computed, params_default altitude (PLAN middle of the 10-50 range)
n.V_min = p.wind.V_min;             % [m/s] SOURCE: computed, params_default V_min (PLAN)
n.V_band = 0.02;                    % [-] NUMERIC: Dryden discretization recomputed when V leaves a 2% band

% --- training paths --------------------------------------------------------------------------
n.path.hover = 10;                  % [s] CHECK: criterion, hover before the path
n.path.ramp = 10;                   % [s] NUMERIC: minimum-jerk envelope from hover into the path
n.path.n_sin = 3;                   % [-] CHECK: criterion, sinusoids per axis
n.path.amp_max = 20;                % [m] NUMERIC: sinusoid amplitude, uniform in [0, 20] m
n.path.period = [20 120];           % [s] NUMERIC: sinusoid period, uniform
n.path.vc_max = 5;                  % [m/s] NUMERIC: constant velocity, uniform in a disc of this radius
n.path.v_max = 8;                   % [m/s] CHECK: criterion, speed limit (scaled down when exceeded)
n.path.a_max = 3;                   % [m/s^2] CHECK: criterion, acceleration limit
n.path.check_dt = 0.5;              % [s] NUMERIC: grid of the limit check
n.path.air_max = 10;                % [m/s] CHECK: criterion amendment 1, mean airspeed |v_ref - w_bar| limit (tilt limit 0.6)

% --- methods --------------------------------------------------------------------------------
n.methods = {'N0', 'N1', 'N2', 'N3', 'N4'};   % SOURCE: criterion, none, DOB, EKF + drag, Dryden-Kalman, NN
n.dob_omega = [0.5 1 2 5];          % [rad/s] CHECK: criterion, DOB bandwidth grid (chosen on the training flights)
n.pseudo_dt = 1;                    % [s] CHECK: criterion, wind pseudo-measurements at 1 Hz
n.drag_cases = {'main', 'Dm', 'Dp'};   % SOURCE: criterion, estimator D2 per seed / -15% / +15%
n.drag_u = [NaN -1 1];              % [-] SOURCE: criterion, u of the cases (NaN = drawn per seed)

% --- network --------------------------------------------------------------------------------
n.nn.rate = 5;                      % [Hz] CHECK: criterion, input samples and output rate
n.nn.window = 2;                    % [s] SOURCE: user, input window <= 2 s
n.nn.n_feat = 11;                   % [-] CHECK: criterion, acc (2), gyro (3), tilt (2), velocity (2), commanded tilt (2)
n.nn.hidden = [24 24];              % [-] CHECK: criterion, two tanh layers (3314 parameters < 5000, user)
n.nn.lr = 1e-3;                     % [-] NUMERIC: Adam learning rate
n.nn.beta = [0.9 0.999];            % [-] NUMERIC: Adam moment decays
n.nn.adam_eps = 1e-8;               % [-] NUMERIC: Adam denominator floor
n.nn.batch = 256;                   % [-] NUMERIC: minibatch size
n.nn.epochs = 300;                  % [-] NUMERIC: at most 300 epochs
n.nn.patience = 20;                 % [-] NUMERIC: early stopping on the validation loss
n.nn.init_seed = 1;                 % [-] NUMERIC: weight initialization (Xavier) and batch order
n.nn.bound_pct = 99.9;              % [%] CHECK: criterion, output bound = 99.9th percentile of |target| (training)
n.nn.max_params = 5000;             % [-] SOURCE: user, < 5k parameters

% --- escape-time feasibility (analysis/criterion_escape.md) ---------------------------------
% [STIM] NovAtel, "OEM-IMU-STIM300 sensor specifications" (values provided by Safran;
%        docs.novatel.com, read 2026-10-29). [RS] as WP1BS_PARAMS (ADIS16448 defaults).
n.esc.seeds_cal = 93001:93050;      % [-] CHECK: criterion, Dryden calibration seeds
n.esc.W = [20 50];                  % [m] SOURCE: user, corridor widths
n.esc.chi2_95 = 5.991;              % [-] SOURCE: computed, chi^2 quantile 0.95 with 2 dof (-2 log 0.05)
n.esc.alpha = 0.10;                 % [-] SOURCE: user, conformal target coverage 90%
n.esc.cal_sweep = 2;                % [-] CHECK: criterion step 0, take-off calibration cycles
n.esc.e0_consider = [22 23];        % [-] CHECK: criterion step 0, drag scale as consider states
n.esc.grades = {'G1', 'G0', 'T'};   % SOURCE: user, IMU grades current, industrial, tactical
it.gyro_density = 0.15/60*d2r;      % [rad/s/sqrt(Hz)] SOURCE: [STIM] angular random walk 0.15 deg/sqrt(h)
it.q_bg = 0;                        % [rad/s/sqrt(s)] SOURCE: [STIM], no rate random walk given (Gauss-Markov bias only, as G1)
it.bg_gm_sig0 = 0.3/3600*d2r;       % [rad/s] SOURCE: [STIM] bias instability 0.3 deg/h, stationary Gauss-Markov std (G1 convention)
it.bg_gm_tau = 1.0e+3;              % [s] SOURCE: [RS] ADIS16448 gyro bias correlation time (STIM300 gives none; borrowed, flagged)
it.bg_gm_q = 2*it.bg_gm_sig0^2/it.bg_gm_tau;   % [rad^2/s^3] SOURCE: computed, stationary Gauss-Markov
it.sig0_bg = p.imu.gyro.bias_bound/sqrt(3);    % [rad/s] STATE: turn-on bias not given; Gaussian with the std of the G1 uniform tolerance, E0 prior to match
it.acc_noise = 0.07/60;             % [m/s^2/sqrt(Hz)] SOURCE: [STIM] velocity random walk 0.07 m/s/sqrt(h)
it.q_ba = 0;                        % [m/s^2/sqrt(s)] SOURCE: [STIM], none given (Gauss-Markov bias only)
it.ba_gm_sig0 = 0.04e-3*p.g;        % [m/s^2] SOURCE: [STIM] accelerometer bias instability 0.04 mg, stationary Gauss-Markov std
it.ba_gm_tau = 300;                 % [s] SOURCE: [RS] ADIS16448 accelerometer bias correlation time (borrowed, flagged)
it.ba_gm_q = 2*it.ba_gm_sig0^2/it.ba_gm_tau;   % [m^2/s^5] SOURCE: computed, stationary Gauss-Markov
it.sig0_ba = p.imu.acc.bias_bound/sqrt(3)*[1; 1; 1];   % [m/s^2] STATE: turn-on bias not given; G1 tolerance std, E0 prior to match
n.esc.imu_T = it;                   % SOURCE: computed, tactical grade (STIM300)
% --- escape-time v2 (analysis/criterion_escape_v2.md) ----------------------------------------
% [ADIS] ADIS16448 Rev. H parametric table as reproduced by radiolocman.com (datasheet di=449187,
%        read 2026-10-29; the analog.com PDF returned 503 to this session).
n.esc2.seeds_test = 93201:93400;    % [-] SOURCE: user, N = 200 new test seeds (criterion v2 amendment 1; was 93101-93300)
n.esc2.seeds_cal = 94001:94200;     % [-] CHECK: criterion v2, measured-wind calibration seeds
n.esc2.test_days = {'2018-11-01', '2018-11-05', '2018-11-08', '2018-11-10', '2018-11-20', '2018-11-28', '2018-12-03', '2018-12-06', '2018-12-10', '2018-12-14', '2018-12-27'};   % SOURCE: criterion v2, MoTUS days not used in v1
n.esc2.v1_days = {'2018-11-15', '2018-11-25', '2018-12-20'};   % SOURCE: criterion v2, v1 days (calibration only)
n.esc2.alpha = 0.10;                % [-] SOURCE: user, 90% coverage target
n.esc2.cov_min = 0.90;              % [-] SOURCE: user, coverage >= 90%
n.esc2.cp_min = 0.85;               % [-] SOURCE: user, Clopper-Pearson lower bound >= 85%
n.esc2.eff_min = 0.80;              % [-] SOURCE: user, median T_M / T_true >= 0.80
n.esc2.sens_variants = {'drift_lower', 'head_q', 'head_3'};   % SOURCE: criterion v2 amendment 2, G1 sensitivity runs (main drag case, main calibration)
n.esc2.grades = {'G1', 'I', 'T'};   % SOURCE: user, current (ICM-20689), industrial (ADIS16448), tactical (STIM300)
ii.gyro_density = 0.66/60*d2r;      % [rad/s/sqrt(Hz)] SOURCE: [ADIS] gyro angular random walk 0.66 deg/sqrt(h)
ii.q_bg = 0;                        % [rad/s/sqrt(s)] SOURCE: [ADIS], no rate random walk given (Gauss-Markov bias only)
ii.bg_gm_sig0 = 14.5/3600*d2r;      % [rad/s] SOURCE: [ADIS] gyro in-run bias stability 14.5 deg/h, stationary Gauss-Markov std
ii.bg_gm_tau = 1.0e+3;              % [s] SOURCE: [RS] ADIS16448 default correlation time (not in [ADIS] table; borrowed)
ii.bg_gm_q = 2*ii.bg_gm_sig0^2/ii.bg_gm_tau;   % [rad^2/s^3] SOURCE: computed, stationary Gauss-Markov
ii.sig0_bg = 0.5*d2r;               % [rad/s] SOURCE: [ADIS] gyro bias repeatability 0.5 deg/s, used as the turn-on 1 sigma
ii.acc_noise = 2*2.0e-3;            % [m/s^2/sqrt(Hz)] SOURCE: [RS] kDefaultAdisAccelerometerNoiseDensity (not in the [ADIS] table read; borrowed)
ii.q_ba = 0;                        % [m/s^2/sqrt(s)] SOURCE: [ADIS], none given
ii.ba_gm_sig0 = 250e-6*p.g;         % [m/s^2] SOURCE: [ADIS] accelerometer in-run bias stability 250 ug, stationary Gauss-Markov std
ii.ba_gm_tau = 300;                 % [s] SOURCE: [RS] ADIS16448 default correlation time (borrowed)
ii.ba_gm_q = 2*ii.ba_gm_sig0^2/ii.ba_gm_tau;   % [m^2/s^5] SOURCE: computed, stationary Gauss-Markov
ii.sig0_ba = 20.0e-3*9.8*[1; 1; 1]; % [m/s^2] SOURCE: [RS] kDefaultAdisAccelerometerTurnOnBiasSigma (not in the [ADIS] table read; borrowed)
n.esc2.imu_I = ii;                  % SOURCE: computed, industrial grade (ADIS16448)

% --- motor vibration (WPN_SIMULATE opt.vib = entry of the ranges; off by default) -----------
% [APv] ArduPilot Copter docs, "Measuring Vibration" (read 2026-10-29): VIBE = RMS of the raw
%       accelerometer above 5 Hz. [MPU] InvenSense PS-MPU-6000A-00 rev 3.1, Sec. 6.1 (Pixhawk 1).
n.vib.acc_rms_range = [0 15 30 0.15 0.85 2.8 2.2];   % [m/s^2] RANGE: per-sample std at hover: 0 off; entries 2-3 [APv] 3DR IRIS raw normally below 15, peaks to 30 (= limit of normally acceptable): raw level before the autopilot low-pass, an upper bound; entries 4-6 from B2a (analysis/staged/B2a.md, 20 real PX4 vehicles) drag-fit residual RMSE after the autopilot filters, 0.15-0.85, one vehicle 2.8 (vibration plus unmodelled effects: an upper bound of the post-filter vibration); entry 7 from RV1b (analysis/staged/env/RV1b.md): 2.2, the upper end of the real Pixhawk 4 vehicles that pass PX4's own vibration rules (borderline vehicle, user 2026-11-14)
n.vib.gyro_gsens_range = [0 0.015 0.1 0.1 0.1 0.1 0.1]*d2r/p.g;   % [rad/s per m/s^2] RANGE: gyro linear-acceleration sensitivity: 0; [ADIS] 0.015 deg/s/g; [MPU] 0.1 deg/s/g (ICM-20689 gives none)
n.vib.exp_omega = 2;                % [-] SOURCE: rotating-imbalance force m e Omega^2, amplitude ~ Omega^2

% --- GNSS velocity (Doppler; WPN_SIMULATE opt.gnss_vel, stage G1; off by default) -------------
% [UBX] u-blox NEO-M8 data sheet UBX-15031086 R14, Table 1: velocity accuracy 0.05 m/s (note 2: 50 % at 30 m/s).
n.gnss_vel.sigma_range = 0.05./[1.1774, 0.6745];   % [m/s] RANGE: per-axis std, [UBX] 0.05 m/s at 50 % read as a 2D circular figure (/1.1774) or a per-axis one (/0.6745); drawn uniform per flight

% --- statistics ------------------------------------------------------------------------------
n.boot_n = 2000;                    % [-] CHECK: criterion, bootstrap resamples
n.boot_seed = 1;                    % [-] CHECK: criterion, bootstrap seed
n.d2r = d2r;                        % SOURCE: computed, degree
end
