function P = default_params()
%DEFAULT_PARAMS Nominal parameters of the yaw-modulated GNSS-denied quadrotor study.
%   P = DEFAULT_PARAMS() returns a struct with every simulation, vehicle,
%   environment, sensor, estimator and controller parameter. All units SI.
%
%   Frames: world W is x East, y North, z Up. Body B is x forward, y left,
%   z up (thrust axis). Attitude R maps body vectors into the world frame.

d2r = pi/180;

P.g = 9.81;

% --- Simulation -------------------------------------------------------------
P.sim.dt = 0.01;              % [s] truth, IMU and control rate (100 Hz)
P.sim.T = 100;                % [s] flight duration
P.sim.seed = 1;

% --- Vehicle ----------------------------------------------------------------
P.quad.m = 1.5;                         % [kg]
P.quad.J = diag([0.029 0.029 0.055]);   % [kg m^2]
P.quad.drag = diag([0.40 0.40 0.05]);   % [1/s] linear rotor-drag coefficients per unit mass
P.quad.T_min = 0.1*P.quad.m*P.g;        % [N]
P.quad.T_max = 2.5*P.quad.m*P.g;        % [N]
P.quad.tau_max = [2; 2; 0.5];           % [N m]

% --- Wind: mean wind + Dryden turbulence (MIL-F-8785C, low altitude) ---------
P.wind.mean_speed = 5;          % [m/s]
P.wind.mean_dir = 60*d2r;       % [rad] direction the wind blows towards, from +x (East), CCW
P.wind.turbulence = true;
P.wind.W20 = 5;                 % [m/s] wind speed at 20 ft that sets the turbulence intensity
P.wind.intensity_scale = 1;     % multiplies all turbulence intensities
P.wind.altitude = 10;           % [m] altitude used for scale lengths/intensities
P.wind.convection_speed = 5;    % [m/s] speed at which frozen turbulence is swept past the vehicle

% --- Reference trajectory: figure-eight (lemniscate of Gerono) ---------------
P.traj.center = [0; 0; 10];     % [m]
P.traj.size = 8;                % [m] half-width along x
P.traj.period = 30;             % [s] one figure-eight
P.traj.hover_time = 5;          % [s] hover before the trajectory starts
P.traj.ramp_time = 6;           % [s] smooth speed ramp-up

% --- IMU (truth) -------------------------------------------------------------
P.imu.gyro_noise = 3e-4;                  % [rad/s/sqrt(Hz)], datasheet x3 for vibration
P.imu.acc_noise = 0.01;                   % [m/s^2/sqrt(Hz)], datasheet x3 for vibration
P.imu.gyro_bias = [0.010; -0.008; 0.006]; % [rad/s] initial bias
P.imu.acc_bias = [0.15; -0.12; 0.08];     % [m/s^2] initial bias
P.imu.gyro_bias_rw = 2e-5;                % [rad/s^2/sqrt(Hz)]
P.imu.acc_bias_rw = 1e-3;                 % [m/s^3/sqrt(Hz)]

% --- Aiding sensors (no GNSS) -------------------------------------------------
P.flow.rate = 20;               % [Hz] optical flow + rangefinder: body-frame horizontal velocity
P.flow.noise = 0.08;            % [m/s]
P.flow.outage = [60 80];        % [s] interval with no flow (featureless terrain); [] for none
P.alt.rate = 20;                % [Hz] rangefinder/barometer altitude
P.alt.noise = 0.05;             % [m]
P.mag.rate = 10;                % [Hz] magnetometer heading
P.mag.noise = 2*d2r;            % [rad]

% --- Error-state EKF ----------------------------------------------------------
P.est.init_att_err = [1.5; -1.5; 4]*d2r;  % [rad] initial attitude error (body frame)
P.est.sig0.pos = 0.1;           % [m]
P.est.sig0.vel = 0.3;           % [m/s]
P.est.sig0.att = [2; 2; 5]*d2r; % [rad]
P.est.sig0.bg = 0.02;           % [rad/s]
P.est.sig0.ba = 0.2;            % [m/s^2]
P.est.sig0.wind = 4;            % [m/s]
P.est.wind_rw = 0.35;           % [m/s/sqrt(s)] horizontal wind random walk
P.est.drag = P.quad.drag;       % drag coefficients assumed by the filter
P.est.drag_rate = 20;           % [Hz] drag (accelerometer) updates
P.est.drag_model_noise = 0.15;  % [m/s^2] unmodelled aerodynamics / turbulence

% --- Geometric tracking controller --------------------------------------------
P.ctrl.wn_pos = [1.5; 1.5; 2.0]; % [rad/s]
P.ctrl.zeta_pos = 0.9;
P.ctrl.wn_att = [10; 10; 5];     % [rad/s]
P.ctrl.zeta_att = 0.8;
P.ctrl.drag_ff = true;           % cancel estimated drag (uses the wind estimate)

% --- Monte Carlo ---------------------------------------------------------------
P.mc.runs = 5;
end
