function p = params_default()
%PARAMS_DEFAULT Default parameters of the ERR study (PLAN.md, "Tham số mặc định").
%   p = PARAMS_DEFAULT() returns one struct with every parameter. SI units,
%   angles in rad, NED frame, R maps body to NED, Hamilton quaternion [w x y z].
%
%   Every value carries one of three tags in its comment (PARAM_SOURCE_TAGS
%   checks this in check_phase0 and the tests):
%     SOURCE:      a published value, cited by table, section or equation:
%                    CB  = Chen & Bai, "Model-Based Invariant Filters for Quadcopter
%                          Wind Estimation", IEEE TAES 62 (2026) 528-537 (SK8);
%                    ICM = TDK InvenSense ICM-20689 datasheet, DS-000114 rev. 2.2
%                          (2018-03-14), Table 1 gyroscope, Table 2 accelerometer;
%                  or a value computed from tagged values (the formula is given).
%     ASSUMPTION:  a chosen value and the reason for it. PLAN.md defaults are
%                  assumptions; "user" marks a decision of the user (2026-10-13).
%     NO_SOURCE:   a physical value with no published data; kept as a sweep variable.
%   Quantities drawn per Monte Carlo run (IMU bias, scale factor, cross-axis,
%   temperature coefficient, estimator drag error) are stored as bounds; the
%   simulation draws them from the run's RandStream (CLAUDE.md rule 4).

d2r = pi/180;                       % [rad/deg] SOURCE: definition of the degree

p.g = 9.80665;                      % [m/s^2] SOURCE: standard gravity (3rd CGPM, 1901); also converts mg and ug

% --- UAV: SK8 -------------------------------------------------------------------
p.uav.m = 7.910;                    % [kg] SOURCE: CB Table II
p.uav.motor_to_motor = 1.0414;      % [m] SOURCE: CB Table II
p.uav.arm = p.uav.motor_to_motor/2; % [m] ASSUMPTION: motor-to-motor length read as the diagonal of an X frame
% Inertia: CB give none. Point-mass estimate from the frame geometry, X frame,
% arms along the diagonals at 45 deg to the body axes, r = p.uav.arm:
%   4 motors (motor + propeller + ESC), points at r:   Ixx = Iyy = 4 m r^2/2, Izz = 4 m r^2
%   4 arms, thin rods from 0 to r:                     Ixx = Iyy = 4 m r^2/6, Izz = 4 m r^2/3
%   rest of the mass, solid box side a, height c:      Ixx = Iyy = m (a^2 + c^2)/12, Izz = m a^2/6
% This gives about diag(0.28, 0.28, 0.54) kg m^2. J is not used in Phases 0-1.
p.uav.J_geom.m_motor = 0.35;        % [kg] ASSUMPTION: each motor + propeller + ESC
p.uav.J_geom.m_arm = 0.10;          % [kg] ASSUMPTION: each arm
p.uav.J_geom.body_side = 0.35;      % [m] ASSUMPTION: central box, square side a
p.uav.J_geom.body_height = 0.15;    % [m] ASSUMPTION: central box height c
p.uav.J = inertia_x_frame(p.uav);   % [kg m^2] SOURCE: computed from p.uav.m, p.uav.arm, p.uav.J_geom (above)
p.uav.J_rel_sensitivity = 0.30;     % [-] ASSUMPTION: user, sensitivity case J x (1 +/- 0.30)

% --- Thrust ---------------------------------------------------------------------
% f_c = a1 - a2*sum(p_i) - a3*V + a4*sum(p_i^2) + a5*sum(p_i)*V,
% p_i normalised PWM of motor i, V normalised battery voltage.
p.thrust.poly = [78.2270 1.0525 0.6386 0.8445 1.1095];   % [N] SOURCE: CB eq. (30)
p.thrust.kT_rel_error = 0.05;       % [-] ASSUMPTION: PLAN.md, thrust coefficient known to +/-5%

% --- Rotor drag -----------------------------------------------------------------
% Force on the vehicle, body frame, v_r = R'(v - w):
%   f_d(v_r) = -(d0 + D1 v_r + D2 |v_r| v_r)
% CB eq. (5) is the bracket; the force opposes v_r (CB eq. (27)). CB Sec. IV-B
% fitted the linear model alone and the quadratic model alone; the quadratic
% fit gave the lower wind RMSE (CB Tables VI vs VIII). Truth: quadratic fit.
p.drag.d0 = zeros(3, 1);            % [N] SOURCE: CB Sec. IV-B, neither fitted model has an offset
p.drag.D1 = zeros(3);               % [N s/m] SOURCE: CB Sec. IV-B, quadratic-only fit
p.drag.D2 = diag([0.36 0.28 0.35]); % [N s^2/m^2] SOURCE: CB Sec. IV-B, quadratic fit
% Estimator drag model (no inverse crime): each diagonal entry of D2 is the
% truth value times (1 + u), u drawn per run uniform in +/-est_rel_error.
p.drag.est_rel_error = 0.15;        % [-] ASSUMPTION: user (bound); uniform draw per run
% Sensitivity case: CB's linear fit as the truth model.
p.drag.linear_fit.d0 = zeros(3, 1);              % [N] SOURCE: CB Sec. IV-B, no offset
p.drag.linear_fit.D1 = diag([2.74 1.44 2.67]);   % [N s/m] SOURCE: CB Sec. IV-B, linear fit
p.drag.linear_fit.D2 = zeros(3);                 % [N s^2/m^2] SOURCE: CB Sec. IV-B, linear-only fit

% --- Wind: mean + Dryden (MIL-F-8785C, low altitude) ----------------------------
p.wind.mean_speed = 7.0;            % [m/s] SOURCE: CB Table III, calibration flight 7.00 (tests 6.13-8.49)
p.wind.mean_dir = 30*d2r;           % [rad] ASSUMPTION: direction the wind blows toward, from North; off the axes
p.wind.sigma_u = 1.5;               % [m/s] ASSUMPTION: PLAN.md; CB report no turbulence intensity
p.wind.altitude = 20;               % [m] ASSUMPTION: PLAN.md
p.wind.V_min = 2;                   % [m/s] ASSUMPTION: PLAN.md, floor on the Dryden convection speed
p.wind.standard = 'MIL-F-8785C';    % ASSUMPTION: PLAN.md and CLAUDE.md rule 1, own shaping filters

% --- IMU: TDK InvenSense ICM-20689 ----------------------------------------------
% CB name only "Pixhawk in-built IMU" (Table II); the part is the user's choice.
% Measurement model per axis set (gyro, accelerometer):
%   y = (I + S) x + b0 + c*dT(t) + n,
% S: diagonal = scale factor, off-diagonal = cross-axis; b0: initial bias;
% c: temperature coefficient; n: white noise of the given density.
% Per run and per element, S, b0 and c are uniform in +/- their bound. The
% estimator does not know S (misalignment unknown). No residual bias is
% assumed: the EKF estimates b during the GNSS-aided phase, whose trajectory
% includes maneuvers (not pure hover), and the residual bias at t_loss is
% logged as an output.
p.imu.part = 'ICM-20689';           % ASSUMPTION: user; values below from ICM Tables 1-2
p.imu.rate = 200;                   % [Hz] SOURCE: CB Table II and Sec. IV-A

p.imu.gyro.noise_density = 0.006*d2r;     % [rad/s/sqrt(Hz)] SOURCE: ICM Table 1, typ 0.006 deg/s/sqrt(Hz)
p.imu.gyro.noise_density_max = 0.01*d2r;  % [rad/s/sqrt(Hz)] SOURCE: ICM Table 1, max 0.01 deg/s/sqrt(Hz); stress case
p.imu.gyro.bias_bound = 5*d2r;            % [rad/s] SOURCE: ICM Table 1, initial ZRO tolerance +/-5 deg/s
p.imu.gyro.temp_coef_bound = 0.05*d2r;    % [rad/s/degC] SOURCE: ICM Table 1, ZRO variation over temperature +/-0.05 deg/s/degC
p.imu.gyro.scale_bound = 0.02;            % [-] SOURCE: ICM Table 1, scale factor tolerance typ +/-2%
p.imu.gyro.scale_bound_max = 0.03;        % [-] SOURCE: ICM Table 1, scale factor tolerance min/max +/-3%; stress case
p.imu.gyro.cross_axis_bound = 0.02;       % [-] SOURCE: ICM Table 1, cross-axis sensitivity typ +/-2%

p.imu.acc.noise_density = 150e-6*p.g;     % [m/s^2/sqrt(Hz)] SOURCE: ICM Table 2, typ 150 ug/sqrt(Hz)
p.imu.acc.noise_density_max = 210e-6*p.g; % [m/s^2/sqrt(Hz)] SOURCE: ICM Table 2, max 210 ug/sqrt(Hz); stress case
p.imu.acc.bias_bound = 80e-3*p.g;         % [m/s^2] SOURCE: ICM Table 2, zero-g initial tolerance +/-80 mg
p.imu.acc.temp_coef_bound = 0.75e-3*p.g;  % [m/s^2/degC] SOURCE: ICM Table 2, zero-g change vs temperature +/-0.75 mg/degC
p.imu.acc.scale_bound = 0.02;             % [-] SOURCE: ICM Table 2, sensitivity initial tolerance typ +/-2%
p.imu.acc.cross_axis_bound = 0.02;        % [-] SOURCE: ICM Table 2, cross-axis sensitivity typ +/-2%

% Temperature: dT(t) grows linearly from 0 at t_loss to temp.dT at the end of the outage.
p.imu.temp.dT = 2;                  % [degC] ASSUMPTION: user, default
p.imu.temp.dT_sweep = 0:5;          % [degC] ASSUMPTION: user, sweep 0-5
p.imu.temp.profile = 'linear';      % ASSUMPTION: dT grows linearly over the outage
p.imu.scale_sweep = [0.001 0.003 0.01 0.02 0.03];   % [-] ASSUMPTION: user, scale-factor sweep 0.1-3%

% Bias random walk and bias instability: no Allan variance is published for
% the ICM-20689 (the datasheet has none). Nominal 0; the sweeps set their size.
% Bias instability is modelled as a first-order Gauss-Markov process.
p.imu.gyro.bias_rw = 0;                                % [rad/s/sqrt(s)] NO_SOURCE: nominal off
p.imu.gyro.bias_rw_sweep = [0 1e-5 3e-5 1e-4 3e-4 1e-3];   % [rad/s/sqrt(s)] NO_SOURCE
p.imu.gyro.bias_instability = 0;                       % [rad/s] NO_SOURCE: nominal off
p.imu.gyro.bias_instability_sweep = [0 1 3 10 30]*d2r/3600;   % [rad/s] NO_SOURCE: 0-30 deg/h
p.imu.acc.bias_rw = 0;                                 % [m/s^2/sqrt(s)] NO_SOURCE: nominal off
p.imu.acc.bias_rw_sweep = [0 3e-4 1e-3 3e-3 1e-2 3e-2];    % [m/s^2/sqrt(s)] NO_SOURCE: range of PLAN.md (0.003 x0.1-x10)
p.imu.acc.bias_instability = 0;                        % [m/s^2] NO_SOURCE: nominal off
p.imu.acc.bias_instability_sweep = [0 20 50 100 200]*1e-6*p.g;   % [m/s^2] NO_SOURCE: 0-200 ug
p.imu.bias_instability_tau = 100;                      % [s] NO_SOURCE: Gauss-Markov correlation time

% --- Magnetometer ---------------------------------------------------------------
p.mag.rate = 200;                   % [Hz] SOURCE: CB Sec. IV-A, logged with the IMU
p.mag.heading_noise = 0.5*d2r;      % [rad] ASSUMPTION: PLAN.md
p.mag.disturbance = 0;              % [rad] ASSUMPTION: PLAN.md, bounded delta_m (sweep 0-5 deg)
p.mag.inclination = 30*d2r;         % [rad] ASSUMPTION: only the field direction matters here
p.mag.B_ned = [cos(p.mag.inclination); 0; sin(p.mag.inclination)];   % [-] SOURCE: computed from p.mag.inclination, unit field

% --- Barometer / altitude -------------------------------------------------------
p.baro.rate = 20;                   % [Hz] ASSUMPTION: PLAN.md (CB Table II: LiDAR altitude at 20 Hz)
p.baro.noise = 0.3;                 % [m] ASSUMPTION: PLAN.md

% --- GNSS before t_loss ---------------------------------------------------------
p.gnss.rate = 5;                    % [Hz] SOURCE: CB Table II and Sec. IV-A
p.gnss.sigma_h = 1.5;               % [m] ASSUMPTION: PLAN.md, horizontal, first-order Gauss-Markov
p.gnss.gm_tau = 60;                 % [s] ASSUMPTION: PLAN.md

% --- Outage ---------------------------------------------------------------------
p.outage.t_loss = 60;               % [s] ASSUMPTION: PLAN.md, at least 60 s with GNSS before the loss
p.outage.duration = 120;            % [s] ASSUMPTION: PLAN.md (sweep 30-300 s)

% --- Yaw excitation -------------------------------------------------------------
p.yaw.amp = 180*d2r;                % [rad] ASSUMPTION: PLAN.md, sweep +/-Psi
p.yaw.rate = 30*d2r;                % [rad/s] ASSUMPTION: PLAN.md, sweep rate omega
p.yaw.gamma_on = NaN;               % [m/s^2] NO_SOURCE: PLAN.md fixes it in Phase 5
p.yaw.gamma_off = NaN;              % [m/s^2] NO_SOURCE: PLAN.md fixes it in Phase 5

% --- Simulation / Monte Carlo ---------------------------------------------------
p.sim.dt_truth = 1e-3;              % [s] ASSUMPTION: PLAN.md
p.sim.dt_filter = 1/p.imu.rate;     % [s] SOURCE: computed from p.imu.rate (5 ms, as PLAN.md)
% 95% interval of a 95% coverage estimate from N runs: +/-1.96 sqrt(0.95*0.05/N),
% i.e. +/-6% for N = 50 and +/-3% for N = 200.
p.mc.runs = 50;                     % [-] ASSUMPTION: user, runs during development
p.mc.runs_report = 200;             % [-] ASSUMPTION: user and PLAN.md, reported results and coverage gates
p.mc.seed0 = 1;                     % [-] ASSUMPTION: first seed, arbitrary

% --- Phase 1: observability analysis --------------------------------------------
% Evaluation point "hover" = equilibrium: ground velocity 0 and v' = 0 (thrust
% and tilt balance gravity and drag in the wind); found by OBS_HOVER_POINT.
% The remaining values are distinct and non-special (van Breugel, CDC 2021).
% Evaluating away from equilibrium makes the vehicle accelerate, which adds
% information a hovering vehicle does not have.
a.x0.p = [7; 11; -13];              % [m] ASSUMPTION: distinct non-special values (van Breugel, CDC 2021)
a.x0.ba = [0.02; -0.03; 0.05];      % [m/s^2] ASSUMPTION: distinct non-special values
a.x0.bg = [0.007; -0.011; 0.013];   % [rad/s] ASSUMPTION: distinct non-special values
a.x0.w = [6; 3; 2];                 % [m/s] ASSUMPTION: NED wind, |w| = 7 m/s as CB Table III
a.hover_yaw = 47*d2r;               % [rad] ASSUMPTION: non-special heading
a.trim_tol = 1e-15;                 % [-] ASSUMPTION: numerical, fixed-point tolerance on R
a.trim_maxit = 5000;                % [-] ASSUMPTION: numerical
a.B_ned = [2; 1; 2]/3;              % [-] ASSUMPTION: unit field with an East component (41.8 deg inclination)
a.yaw_rate_c = 0.5;                 % [rad/s] ASSUMPTION: case (c) body rate about the thrust axis (~29 deg/s)
a.rank_tol = 1e-9;                  % [-] ASSUMPTION: numerical, singular value / largest below this = zero
a.null_tol = 1e-6;                  % [-] ASSUMPTION: numerical, |component| of a unit null vector below this = not involved
a.lie_order = 2;                    % [-] SOURCE: CB Sec. III.C, O = [H0; H1; H2]
% Cases of PLAN.md Phase 1. Case (a) uses CB's sensor set (GPS, accelerometer,
% magnetometer); (b) and (c) replace GPS with the barometer.
a.cases(1) = struct('name', '(a) GPS, yaw rate 0', ...     % SOURCE: PLAN.md Phase 1, CB sensor set
    'sensors', {{'gps', 'acc', 'mag', 'qnorm'}}, 'yaw_rate', 0);
a.cases(2) = struct('name', '(b) no GPS, yaw rate 0', ...  % SOURCE: PLAN.md Phase 1
    'sensors', {{'baro', 'acc', 'mag', 'qnorm'}}, 'yaw_rate', 0);
a.cases(3) = struct('name', '(c) no GPS, yaw rate ~= 0', ...   % SOURCE: PLAN.md Phase 1
    'sensors', {{'baro', 'acc', 'mag', 'qnorm'}}, 'yaw_rate', a.yaw_rate_c);
% Drag models analysed (user): the truth (CB quadratic fit, x ~= y) carries the
% Phase 1 gate; the yaw-modulation argument assumes symmetric horizontal drag,
% so the same analysis is logged with x = y = mean of CB's x and y values, and
% with CB's linear fit (the drag sensitivity case).
D2s = p.drag.D2;                    % [N s^2/m^2] SOURCE: computed below from p.drag.D2
D2s(1, 1) = (p.drag.D2(1, 1) + p.drag.D2(2, 2))/2;   % [N s^2/m^2] SOURCE: computed, mean of CB x and y (0.32)
D2s(2, 2) = D2s(1, 1);              % [N s^2/m^2] SOURCE: computed, x = y
a.drag(1) = struct('name', 'asymmetric x ~= y (CB quadratic, truth)', 'gate', true, ...   % SOURCE: CB Sec. IV-B
    'd0', p.drag.d0, 'D1', p.drag.D1, 'D2', p.drag.D2);
a.drag(2) = struct('name', 'symmetric x = y (mean of CB x, y)', 'gate', false, ...       % ASSUMPTION: user
    'd0', p.drag.d0, 'D1', p.drag.D1, 'D2', D2s);
a.drag(3) = struct('name', 'linear (CB linear fit)', 'gate', false, ...                  % SOURCE: CB Sec. IV-B
    'd0', p.drag.linear_fit.d0, 'D1', p.drag.linear_fit.D1, 'D2', p.drag.linear_fit.D2);
% Empirical Gramian over one +/-180 deg sweep at 30 deg/s (4*Psi/omega = 24 s)
% versus fixed yaw, hovering in the mean wind.
a.gramian.dt = 0.01;                % [s] ASSUMPTION: numerical, RK4 step
a.gramian.eps = 1e-4;               % [-] ASSUMPTION: numerical, central-difference perturbation of each state
a.gramian.sensors = {'baro', 'acc', 'mag', 'qnorm'};   % SOURCE: PLAN.md Phase 1, sensors without GPS
% Output scaling only (relative comparison fixed vs sweep).
a.gramian.y_sigma.acc = 0.05;       % [m/s^2] ASSUMPTION: output scale
a.gramian.y_sigma.mag = 0.01;       % [-] ASSUMPTION: output scale
a.gramian.y_sigma.baro = p.baro.noise;   % [m] SOURCE: computed, = p.baro.noise
a.gramian.y_sigma.qnorm = 0.01;     % [-] ASSUMPTION: output scale
a.gramian.null_tol = 1e-12;         % [-] ASSUMPTION: numerical, eigenvalue / max below this = unobservable
                                    % (structural zeros are ~1e-17 of the max, the weakest real direction ~1e-8)
p.analysis = a;
end

function J = inertia_x_frame(uav)
% Inertia of an X frame from point masses (method in PARAMS_DEFAULT).
gm = uav.J_geom;
r = uav.arm;
m_body = uav.m - 4*gm.m_motor - 4*gm.m_arm;
a = gm.body_side;
c = gm.body_height;
Ixx = 4*gm.m_motor*r^2/2 + 4*gm.m_arm*r^2/6 + m_body*(a^2 + c^2)/12;
Izz = 4*gm.m_motor*r^2 + 4*gm.m_arm*r^2/3 + m_body*a^2/6;
J = diag([Ixx, Ixx, Izz]);
end
