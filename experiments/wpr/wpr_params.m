function w = wpr_params(p)
%WPR_PARAMS Settings of WP-R: does online retrodiction improve the current position?
%   w = WPR_PARAMS(p), p = params_default(). Criterion and estimator definitions
%   fixed before any result in analysis/decision_criterion_wpr.md. Every value
%   carries SOURCE / ASSUMPTION / NO_SOURCE (PARAM_SOURCE_TAGS checks this file).
%   Sources: [RU] Rudyk et al., Sensors 20(17):4841, 2020 (G1, as WP1b-sourced);
%   [ICM] ICM-20689 datasheet DS-000114 rev. 2.2; PLAN.md parameter table.
%
%   Truth: Phase 2 2D model (P2D_TRUTH_STEP) with IMU level G1; path: the Phase 2
%   figure-eight, then straight North; alternating yaw sweeps after t_loss.
%   Estimators E0-E6 on the 23-state model (WPR_INDEX), E0 in the loop.
d2r = pi/180;                       % [rad/deg] SOURCE: definition of the degree
q = p.proto2d;                      % SOURCE: computed, Phase 2 block of params_default

% --- Monte Carlo and decision ----------------------------------------------------
w.seeds = q.mc.dev_seed0 + (0:49);  % [-] SOURCE: user, N = 50 development seeds (10001-10050)
w.t_eval = [60 120];                % [s] SOURCE: user, evaluation at t_loss + 60 s and + 120 s
w.useful_min = 0.20;                % [-] SOURCE: user, useful = median current error >= 20% below E0
w.gap_max = 0.20;                   % [-] SOURCE: user, gap <= 20% for the best model-based estimator: no learning component
w.nees_dof = 2;                     % [-] SOURCE: criterion file, NEES of the current horizontal position
w.nees_band = [74.2219 129.5612]/50;   % [-] SOURCE: computed, chi^2 0.025 / 0.975 quantiles of 100 dof (2 dof x N = 50), divided by N
w.boot_n = 2000;                    % [-] ASSUMPTION: bootstrap resamples of the seeds (paired ratio interval)
w.boot_seed = 1;                    % [-] ASSUMPTION: seed of the bootstrap draws
w.log_dt = 1;                       % [s] SOURCE: criterion file, 1 s grid of the past path and of the logs

% --- path ------------------------------------------------------------------------
w.t_straight = q.traj.t_stop;       % [s] SOURCE: computed, end of the Phase 2 figure-eight (50 s)
w.T_ramp = 5;                       % [s] ASSUMPTION: minimum-jerk speed-up from rest, 50-55 s
w.V = 5;                            % [m/s] ASSUMPTION: straight-line ground speed, the WP1 path speed (b.traj.V, user)
w.course = 0;                       % [rad] ASSUMPTION: straight North
w.policy = 'alternating';           % SOURCE: user, alternating yaw sweeps after t_loss
w.yaw_amp = p.yaw.amp;              % [rad] SOURCE: user, +/-180 deg (= p.yaw.amp)
w.yaw_rate = p.yaw.rate;            % [rad/s] SOURCE: user, 30 deg/s (= p.yaw.rate)

% --- IMU level G1 (truth) --------------------------------------------------------
w.g1.bg_gm_sigma = 0.002449*d2r;    % [rad/s] SOURCE: [RU] bias instability B_Z = 0.002449 deg/s (worst axis), as WP1b-sourced G1
w.g1.bg_gm_tau = 100;               % [s] SOURCE: [RU] flat region 20-150 s, user value
w.g1.gyro_thermal = 0;              % [-] SOURCE: user, G1 = compensated gyro: no gyro thermal drift (the Gauss-Markov bias replaces it)
% Accelerometer and white noise as Phase 2 ([ICM] tolerance, coefficient x dT).

% --- estimator model (23 states) ------------------------------------------------
w.est.q_bg = sqrt(2*w.g1.bg_gm_sigma^2/w.g1.bg_gm_tau);   % [rad/s/sqrt(s)] SOURCE: computed, random walk of the G1 Gauss-Markov intensity 2 sigma^2/tau
w.est.sig0_s = p.imu.gyro.scale_bound/sqrt(3);            % [-] SOURCE: computed, [ICM] Table 1 scale factor +/-2%, uniform
w.est.sig0_c = p.imu.gyro.cross_axis_bound/sqrt(3);       % [-] SOURCE: computed, [ICM] Table 1 cross-axis +/-2%, uniform
w.est.sig0_kd = p.drag.est_rel_error/sqrt(3);             % [-] SOURCE: computed, estimator D2 within +/-15% of the truth, uniform
w.est.jac_floor = 1e-9;             % [m/s] ASSUMPTION: numerical, airspeed below which the drag Jacobian uses the linear part only

% --- retrodiction ----------------------------------------------------------------
w.gamma_off = sqrt(2)*0.05;         % [m/s^2] SOURCE: PLAN.md parameter table, residual accelerometer bias 1 sigma = 0.05 m/s^2, two axes
w.trigger_dt = 1;                   % [s] SOURCE: criterion file, trigger checked every 1 s from t_loss
w.e2_passes = 3;                    % [-] SOURCE: criterion file, first pass along the filtered path + 2 re-linearizations
w.e5_every = 10;                    % [s] SOURCE: criterion file, MAP run every 10 s from t_loss + 10 s
w.e5_max_iter = 10;                 % [-] SOURCE: criterion file, Gauss-Newton iterations at most
w.e5_tol = 1e-6;                    % [-] SOURCE: criterion file, relative cost change to stop
w.e5_max_halving = 5;               % [-] ASSUMPTION: step halvings when the cost rises
w.ukf.alpha = 1;                    % [-] SOURCE: criterion file, scaled unscented transform
w.ukf.beta = 2;                     % [-] SOURCE: criterion file
w.ukf.kappa = 0;                    % [-] SOURCE: criterion file
end
