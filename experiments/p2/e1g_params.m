function e = e1g_params(p, w)
%E1G_PARAMS Settings of estimator E1g (analysis/staged/env/E1a_criteria.md), WPN_SIMULATE bank member
%   'e1g' (opt.env.e1). p after WPN_SK8PX4 (platform IMU), w = WPR_PARAMS(p).
e.t0 = w.t_straight + w.T_ramp + 10;   % [s] CHECK: start of the G1 window (TI1_CELLS win(1) = 10 s after the speed-up)
e.T_min = 30;                       % [s] NUMERIC: data before the first gust update (150 fixes at 5 Hz)
e.T_upd = 10;                       % [s] NUMERIC: gust-model update period
e.tau_n = 5;                        % [s] NUMERIC: time constant of the accelerometer white-noise estimate
e.sig_floor = 0.05;                 % [m/s] NUMERIC: floor of the gust-state intensity (keeps its process noise positive)
e.an = p.drag.D2(2, 2)/p.drag.D2(1, 1);   % [-] SOURCE: CB Sec. IV-B, D2_yy / D2_xx (as G1)
e.V_min = p.wind.V_min;             % [m/s] SOURCE: params_default V_min (as G1)
e.n_min = 50;                       % [-] CHECK: as G1 (10 s of fixes)
e.est = 'lag12';                   % CHECK: gust statistic, 2 C_1 - C_2 (E1a); 'lag1' = C_1 alone (stage G1c, cond field e1est)
e.cal = false;                      % CHECK: stage DR drag calibration (cond field e1cal)
e.tc0 = p.proto2d.traj.t_start;     % [s] SOURCE: params_default, start of the figure-eight manoeuvre (calibration window start; window end = t0)
e.n_min_cal = 100;                  % [-] CHECK: fixes needed for a calibration (20 s)
e.chunk = 25;                       % [-] NUMERIC: holdout chunk, fixes (5 s)
e.wmax = 15;                        % [m/s] NUMERIC: wind grid half-width (above the strong class)
e.wstep = 1;                        % [m/s] NUMERIC: wind grid step
e.wtol = 1e-3;                      % [m/s] NUMERIC: FMINSEARCH tolerance on the wind
e.maxfev = 400;                     % [-] NUMERIC: FMINSEARCH evaluations
e.sig_floor_rel = 0.02;             % [-] RANGE: floor of the calibration's claimed relative uncertainty; it drives the result
                                    % (KS: the claim is a RANGE parameter, 1-2 %, picked on calibration seeds at S7)
e.kdv_sig0 = 0.10;                  % [-] SOURCE: Khaghani & Skaloud, RAS 106 (2018): initial parameter error 10 % (1 sigma) (stage G3d, kdall as published)
e.wfit = false;                     % CHECK: stage O2, E1h (bank member 'e1h' sets it): gust sigma and tau from E1H_WIND
e.sf_lag_s = [0.2 0.4 1 2 5 10 20 40];   % [s] CHECK: structure-function lags of E1h (the O1 offline check: 0.2-40 s, plus 0.4 s)
e.sf_nwin = 5;                      % [-] NUMERIC: a lag is used once the window holds 5 x the lag
e.sf_T = logspace(log10(0.5), log10(300), 200);   % [s] NUMERIC: grid of the gust time constant fit
e.e2 = false;                       % CHECK: E2 (PLAN_v5; bank member 'e2' sets it): the wind law identified in flight (E2_WIND_LAW)
e.e2_obs = false;                   % CHECK: E2 v2 (S3b; bank member 'e2o' sets it): the law from the OBSERVED wind (GNSS velocity - drag-model air velocity), not the filtered estimate
e.e2_reobs = false;                 % CHECK: E2 v4 re-observation off by default (V4_criteria.md)
e.e2_dt = 1;                        % [s] CHECK: E2 samples its own wind estimate once a second at a GNSS fix
e.e2_win = 900;                     % [s] CHECK: E2's window of samples (lags up to 300 s; about the GNSS phase before the final pass)
e.e2_lags = [1 2 3 5 7 10 15 20 30 45 60 90 120 180 240 300];   % [s] CHECK: E2's structure-function lags (WS: 1-300 s)
e.e2_npair = 30;                    % [-] NUMERIC: a lag is used with at least 30 sample pairs
e.e2_qfloor = 1e-3;                 % [m/s/sqrt(s)] NUMERIC: floor of the mean-wind random walk (keeps its process noise positive)
e.cal_method = 'batch';             % CHECK: stage O4, E1i (bank member 'e1i' sets 'fem'): drag calibration E1G_DRAGFIT_FEM
e.cal_sig_floor = false;              % CHECK: stage YD diagnosis (e2cf sets it): the calibrated drag's uncertainty at the floor
e.sm_lam0 = 1e-2;                     % [-] NUMERIC: E1G_DRAGFIT_SM Levenberg-Marquardt initial damping
e.sm_lam_max = 1e8;                   % [-] NUMERIC: its largest damping (the step is abandoned above)
e.sm_lam_up = 4;                      % [-] NUMERIC: damping factor after a rejected step
e.sm_lam_down = 3;                    % [-] NUMERIC: damping divisor after an accepted step
e.sm_tol = 1e-8;                      % [-] NUMERIC: relative change of the cost that ends the iterations
e.sm_eps = 1e-9;                      % NUMERIC: speed floor [m/s] and diagonal floor of the damped normal matrix
e.va_iter = 20;                       % [-] NUMERIC: E2_AIR_VELOCITY Newton iterations at most
e.va_rcond = 1e-12;                   % [-] NUMERIC: its Jacobian conditioning below which it stops
e.va_tol = 1e-9;                      % [m/s] NUMERIC: its step size that ends the iterations
e.va_vmin = 1e-6;                     % [m/s] NUMERIC: its airspeed floor (|va| in the Jacobian)
e.va_dqmin = 1e-9;                    % NUMERIC: floor of the quadratic coefficient in its starting value
e.cal_bias_reinit = false;            % CHECK: stage BR (e2b*): the bias state restarts from the calibration's offset
e.dbg_bias_truth = false;            % CHECK: diagnosis only (KS anomaly, ORACLE): the bias state set to the truth at the calibration
e.dbg_kdpath = '';                    % CHECK: diagnosis only (KS anomaly): cut the drag-scale path in the dynamics ('nodyn') or
                                      % in the accelerometer measurement ('nomeas'); '' in every judged run
e.kd_meas = '';                     % CHECK: stage KM, 'inflate' = the drag scale's uncertainty as accelerometer noise (off = Schmidt, as before)
e.dbg_log = false;                    % CHECK: diagnosis only (KS anomaly): log the flying member's states, covariance and
                                      % truth after the first loss (WPN_SIMULATE, S.env.dbg); off in every judged run
e.cal_sig_set = NaN;                  % RANGE: stage KS sweep (KS_criteria.md): if finite, the calibrated drag's relative
                                      % uncertainty is set to it (e2k1 / e2k4 / e2k8: 0.01 / 0.04 / 0.08); NaN = its own
e.sm_blk = 2;                        % [s] NUMERIC: stage DS, wind block of E1G_DRAGFIT_SM (one unknown per block)
e.sm_blk_one = 1e4;                 % [s] NUMERIC: stage CF V7 / e2cmw, a wind block longer than any window (one wind)
e.e2_apply = true;                  % CHECK: stage RN revision 4, false = E2's law identified but not used by the filter (ablation e0cm)
e.sm_iter = 25;                     % [-] NUMERIC: stage DS, Levenberg-Marquardt iterations
e.sm_vref = 5;                      % [m/s] CHECK: stage DS, airspeed of the effective coefficient for sig_rel (the mission speed)
e.sm_c0 = [0.35 0.04; 0.35 0.04];   % NUMERIC: stage DS, solver start [linear 1/s, quadratic 1/m] per axis (not a model value)
e.sm_starts = 1;                    % [-] NUMERIC: stage CF, drag start multipliers of E1G_DRAGFIT_SM (1 = as before)
e.sm_sig_ls = false;                % CHECK: stage CF, floor sig_rel at the fit's least-squares standard error (off = as before)
e.sm_prof = [];                     % [-] NUMERIC: stage CF, drag-scale profile grid (empty = off, as before)
e.sm_prof_q = 3.841;                % [-] SOURCE: chi-square 1 dof, 95 % quantile (profile-likelihood interval)
e.sm_prof_z = 1.96;                 % [-] SOURCE: normal 95 % two-sided quantile (interval half-width -> sd)
e.sm_sig_ac = false;                % CHECK: stage CF, inflate the LS error for the residuals' autocorrelation (off = as before)
e.sm_ac_max = 0.99;                 % [-] NUMERIC: stage CF, cap of that lag-1 autocorrelation (keeps the factor finite)
e.fem_forms = 'LQM';                % CHECK: stage O4 forms of the filter-error fit (L, Q and PX4's mixed M), AIC choice
e.fem_dt = 1/p.gnss.rate;           % [s] SOURCE: computed, GNSS fix interval (the fit's time step)
e.gv_sig = 0.05/0.6745;            % [m/s] SOURCE: [UBX] velocity accuracy 0.05 m/s at 50 %, per-axis reading (the conservative end of WPN_PARAMS n.gnss_vel.sigma_range)
e.fem_q0 = 0.05;                    % [m^2/s^3] NUMERIC: start of the wind random-walk intensity (estimated)
e.fem_b_sig0 = 0.5;                 % [m/s^2] NUMERIC: broad prior std of the accelerometer bias in the fit
e.fem_tolx = 1e-4;                  % [-] NUMERIC: FMINSEARCH tolerance (log parameters)
e.fem_maxfev = 800;                 % [-] NUMERIC: FMINSEARCH evaluations per form
e.fem_h = 1e-3;                     % [-] NUMERIC: Hessian step (log parameters)
e.crc_sig0 = 0.10;                  % [-] SOURCE: Crocoll, diss. KIT 2015, Sec. 6.5: initial parameters from earlier flights, +/-30 % (3 sigma) (stage G3e)
e.reh_on = false;                   % CHECK: stage RH, E1hr (bank member 'e1hr' sets it): rehearsed outages
e.reh_t0 = e.t0;                    % [s] CHECK: stage RH, first rehearsal (start of the straight-leg gust window)
e.reh_every = 30;                   % [s] CHECK: stage RH, one rehearsal every 30 s (back to back)
e.reh_chk = [10 20 30];             % [s] CHECK: stage RH, checkpoints after a rehearsal's start (its length: 30 s)
e.reh_efloor = 1;                   % [m] CHECK: stage RH, floor of the scored error (GNSS position noise level)
e.reh_big = 2;                      % [-] CHECK: stage RH, candidate 4 = nominal gust intensity x 2
e.reh_drift = false;                % CHECK: stage RD, E1hd (bank member 'e1hd' sets it): learned drift removed after the loss
e.reh_nd = 5;                       % [-] CHECK: stage RD, the last 5 completed rehearsals form the drift estimate
e.reh_every_e = 10;                 % [s] CHECK: stage RE, E1he: a rehearsal every 10 s (overlapping)
e.reh_chk_e = 10:10:60;             % [s] CHECK: stage RE, E1he: checkpoints every 10 s, 60 s long (the W 50 distances)
e.reh_nd_e = 15;                    % [-] CHECK: stage RE, E1he: the last 15 rehearsals (the same 150 s span as E1hd's 5 x 30 s)
e.reh_psi_tol = 30*pi/180;          % [rad] CHECK: stage MR, the learned drift correction stops once the heading moved more
e.acc_nd = p.imu.acc.noise_density; % [m/s^2/sqrt(Hz)] SOURCE: platform accelerometer noise density (datasheet; estimator's nominal)
end
