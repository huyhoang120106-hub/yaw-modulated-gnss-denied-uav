function p = params_default()
%PARAMS_DEFAULT Default parameters of the ERR study (PLAN.md, "Tham số mặc định").
%   p = PARAMS_DEFAULT() returns one struct with every parameter. SI units,
%   angles in rad, NED frame, R maps body to NED, Hamilton quaternion [w x y z].
%
%   Main baseline: Chen & Bai, "Model-Based Invariant Filters for Quadcopter
%   Wind Estimation", IEEE TAES 62 (2026) 528-537. Where that paper reports a
%   value it is used; the PLAN.md table values are assumptions. Source tags,
%   also stored per group in p.src:
%     [CB]   Chen & Bai (SK8 quadcopter): Table II, Table III, Sec. IV-B, eq. (30).
%     [PLAN] PLAN.md default table; no published source yet (Phase 3 must
%            replace it with a datasheet or Allan-variance value).
%     [EST]  Our estimate where neither source gives a value; see comment.
%     [TODO] Needed later, no value in either source: NaN until decided.

d2r = pi/180;

p.g = 9.81;                         % [m/s^2]

% --- UAV: SK8 [CB Table II] -------------------------------------------------
p.uav.m = 7.910;                    % [kg] [CB]
p.uav.motor_to_motor = 1.0414;      % [m] [CB]
p.uav.arm = p.uav.motor_to_motor/2; % [m] [EST] motor-to-motor read as the diagonal
% [EST] CB gives no inertia. Point-mass estimate: 4 x 0.35 kg motor+prop+ESC
% at the arm tip (X layout), 4 x 0.1 kg arms, remaining 6.11 kg as a
% 0.35 x 0.35 x 0.15 m box. Confirm before Phase 3 (not used in Phases 0-1).
p.uav.J = diag([0.28 0.28 0.54]);   % [kg m^2]

% --- Thrust ------------------------------------------------------------------
% [CB eq. (30)] f_c = a1 - a2*sum(p_i) - a3*V + a4*sum(p_i^2) + a5*sum(p_i)*V,
% p_i normalised PWM, V normalised battery voltage.
p.thrust.poly = [78.2270 1.0525 0.6386 0.8445 1.1095];   % [CB]
p.thrust.kT_rel_error = 0.05;       % [PLAN] k_T known to +/-5%

% --- Rotor drag: f_d(v_r) = -D1*v_r - D2*|v_r|*v_r (body frame, PLAN.md) -----
% [CB Sec. IV-B] fitted the linear model alone, D = diag(2.74, 1.44, 2.67)
% N s/m, and the quadratic model alone, D = diag(0.36, 0.28, 0.35) N s^2/m^2;
% the quadratic fit gave lower wind RMSE (Tables VI vs VIII). The truth uses
% the quadratic fit; the linear fit is kept as the alternative model.
% CB report magnitudes; here the force opposes v_r.
p.drag.D1 = zeros(3);                         % [N s/m]
p.drag.D2 = diag([0.36 0.28 0.35]);           % [N s^2/m^2] [CB]
p.drag.D1_cb_linear_fit = diag([2.74 1.44 2.67]);   % [N s/m] [CB]
p.drag.rel_model_error = 0.20;                % [PLAN] estimator model off by up to 20%

% --- Wind: mean + Dryden (MIL-F-8785C, low altitude) [PLAN] ---------------------
p.wind.mean_speed = 7.0;            % [m/s] [CB Table III] calibration flight 7.00; tests 6.13-8.49
p.wind.mean_dir = 30*d2r;           % [rad] [EST] direction wind blows toward, from North; arbitrary, off-axis
p.wind.sigma_u = 1.5;               % [m/s] [PLAN] CB report no turbulence intensity
p.wind.altitude = 20;               % [m]   [PLAN]
p.wind.V_min = 2;                   % [m/s] [PLAN] floor on the Dryden convection speed
p.wind.standard = 'MIL-F-8785C';    % [PLAN]

% --- IMU ---------------------------------------------------------------------
p.imu.rate = 200;                   % [Hz] [CB Table II] (same in PLAN)
p.imu.acc_bias_sigma = 0.05;        % [m/s^2] [PLAN] residual bias, 1 sigma (CB pre-calibrate biases)
p.imu.acc_bias_rw = 0.003;          % [m/s^2/sqrt(s)] [PLAN]
p.imu.acc_noise = NaN;              % [m/s^2/sqrt(Hz)] [TODO] in neither source
p.imu.gyro_noise = 0.01*d2r;        % [rad/s/sqrt(Hz)] [PLAN] 0.01 deg/s/sqrt(Hz)
p.imu.gyro_bias_sigma = NaN;        % [rad/s] [TODO] in neither source
p.imu.gyro_bias_rw = NaN;           % [rad/s/sqrt(s)] [TODO] in neither source
p.imu.gyro_scale = 0.005;           % [-] [PLAN] scale-factor error S_g

% --- Magnetometer ---------------------------------------------------------------
p.mag.rate = 200;                   % [Hz] [CB Table II] logged with the IMU
p.mag.heading_noise = 0.5*d2r;      % [rad] [PLAN]
p.mag.disturbance = 0;              % [rad] [PLAN] bounded delta_m
p.mag.inclination = 30*d2r;         % [rad] [EST] field direction only matters here
p.mag.B_ned = [cos(p.mag.inclination); 0; sin(p.mag.inclination)];   % unit field, NED

% --- Barometer / altitude -----------------------------------------------------
p.baro.rate = 20;                   % [Hz] [PLAN] (CB: LiDAR altitude at 20 Hz)
p.baro.noise = 0.3;                 % [m] [PLAN]

% --- GNSS before t_loss -------------------------------------------------------
p.gnss.rate = 5;                    % [Hz] [CB Table II] (same in PLAN)
p.gnss.sigma_h = 1.5;               % [m] [PLAN] horizontal, first-order Gauss-Markov
p.gnss.gm_tau = 60;                 % [s] [PLAN]

% --- Outage ---------------------------------------------------------------------
p.outage.t_loss = 60;               % [s] [PLAN] at least 60 s with GNSS before the loss
p.outage.duration = 120;            % [s] [PLAN]

% --- Yaw excitation ---------------------------------------------------------------
p.yaw.amp = 180*d2r;                % [rad] [PLAN] sweep +/-Psi
p.yaw.rate = 30*d2r;                % [rad/s] [PLAN] sweep rate omega
p.yaw.gamma_on = NaN;               % [m/s^2] [PLAN] fixed in Phase 5
p.yaw.gamma_off = NaN;              % [m/s^2] [PLAN] fixed in Phase 5

% --- Simulation / Monte Carlo ------------------------------------------------------
p.sim.dt_truth = 1e-3;              % [s] [PLAN]
p.sim.dt_filter = 5e-3;             % [s] [PLAN] (= CB IMU period)
p.mc.runs = 200;                    % [PLAN] (CB used 50 runs per test)
p.mc.seed0 = 1;

% --- Phase 1: observability analysis --------------------------------------------
% Evaluation point "hover" = equilibrium: ground velocity 0 and v' = 0 (thrust
% and tilt balance gravity and drag in the wind); found by OBS_HOVER_POINT.
% The remaining values are distinct and non-special (van Breugel, CDC 2021).
% Evaluating away from equilibrium makes the vehicle accelerate, which adds
% information a hovering vehicle does not have.
a.x0.p = [7; 11; -13];              % [m]
a.x0.ba = [0.02; -0.03; 0.05];      % [m/s^2]
a.x0.bg = [0.007; -0.011; 0.013];   % [rad/s]
a.x0.w = [6; 3; 2];                 % [m/s] NED wind, |w| = 7 m/s (CB mean wind)
a.hover_yaw = 47*d2r;               % [rad]
a.trim_tol = 1e-15;                 % fixed-point tolerance on R
a.trim_maxit = 5000;
a.B_ned = [2; 1; 2]/3;              % unit field for the symbolic model, 41.8 deg inclination
a.yaw_rate_c = 0.5;                 % [rad/s] case (c) body rate about the thrust axis (~29 deg/s)
a.rank_tol = 1e-9;                  % singular value / largest below this = zero
a.null_tol = 1e-6;                  % |component| of a unit null vector below this = not involved
a.lie_order = 2;                    % O = [H0; H1; H2] as in CB Sec. III.C
% Cases of PLAN.md Phase 1. Case (a) uses CB's sensor set (GPS, accelerometer,
% magnetometer); (b) and (c) replace GPS with the barometer.
a.cases(1) = struct('name', '(a) GPS, yaw rate 0', ...
    'sensors', {{'gps', 'acc', 'mag', 'qnorm'}}, 'yaw_rate', 0);
a.cases(2) = struct('name', '(b) no GPS, yaw rate 0', ...
    'sensors', {{'baro', 'acc', 'mag', 'qnorm'}}, 'yaw_rate', 0);
a.cases(3) = struct('name', '(c) no GPS, yaw rate ~= 0', ...
    'sensors', {{'baro', 'acc', 'mag', 'qnorm'}}, 'yaw_rate', a.yaw_rate_c);
% Empirical Gramian over one +/-180 deg sweep at 30 deg/s (4*Psi/omega = 24 s)
% versus fixed yaw, hovering in the mean wind with the default parameters.
a.gramian.dt = 0.01;                % [s]
a.gramian.eps = 1e-4;               % central-difference perturbation of each state
a.gramian.sensors = {'baro', 'acc', 'mag', 'qnorm'};
% Output scaling only (relative comparison fixed vs sweep): acc [m/s^2], mag [-], baro [m], |q|^2 [-].
a.gramian.y_sigma.acc = 0.05;
a.gramian.y_sigma.mag = 0.01;
a.gramian.y_sigma.baro = p.baro.noise;
a.gramian.y_sigma.qnorm = 0.01;
a.gramian.null_tol = 1e-12;         % eigenvalue / max eigenvalue below this = unobservable
                                    % (structural zeros are ~1e-17 of the max, the weakest real direction ~1e-8)
p.analysis = a;

p.src.uav = 'CB Table II (mass, size); J estimated';
p.src.thrust = 'CB eq. (30); kT error PLAN';
p.src.drag = 'CB Sec. IV-B quadratic fit (truth), linear fit kept; model error PLAN';
p.src.wind = 'mean speed CB Table III; turbulence PLAN';
p.src.imu = 'rate CB; noise and bias PLAN; acc noise and gyro bias TODO';
p.src.mag = 'rate CB; noise PLAN';
p.src.baro = 'PLAN (rate matches CB LiDAR)';
p.src.gnss = 'rate CB; error model PLAN';
end
