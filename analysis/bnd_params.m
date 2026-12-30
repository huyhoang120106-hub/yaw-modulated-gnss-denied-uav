function b = bnd_params(p)
%BND_PARAMS Settings of WP1, breaking the tilt-wind null direction (analysis/break_null_direction.md).
%   b = BND_PARAMS(p), p = params_default(). Rank and posterior CRB only: no
%   Monte Carlo, no estimator change, Gate 2 untouched. The decision criterion,
%   the wind model and the baseline were fixed before any result
%   (analysis/decision_criterion.md). Every value carries SOURCE / ASSUMPTION /
%   NO_SOURCE as in config/params_default.m.
%
%   Model (BND_MODEL): drag-aided INS of Phase 1 (p, v, q, b_a, b_g) with
%   wind = w_m + w_g, w_m' = wd, wd first-order Gauss-Markov (stationary std
%   dw/dt, time constant tau_wd), w_g OU gusts; unknown drag scale k_d (3),
%   magnetometer error b_m (3) and GNSS Gauss-Markov error beta (2).
d2r = pi/180;                       % [rad/deg] SOURCE: definition of the degree
t = tws_params(p);                  % SOURCE: computed, settings of the tilt-wind separation analysis (field, tolerances)
e = p.proto2d.est;                  % SOURCE: computed, Phase 2 filter settings

% --- time grid and windows ------------------------------------------------------
b.g = p.g;                          % [m/s^2] SOURCE: computed, = p.g
b.dt = 0.1;                         % [s] ASSUMPTION: numerical, step of the linearisation and of the Riccati recursion; manoeuvre periods >= 2 s
b.t_loss = p.outage.t_loss;         % [s] SOURCE: computed, = p.outage.t_loss (60 s of GNSS before the loss)
b.T_metric = 60;                    % [s] SOURCE: user criterion, tilt CRB over the first 60 s after t_loss
b.T_drift = [60 120];               % [s] SOURCE: user, implied drift at 60 and 120 s
b.T_end = max(b.T_drift);           % [s] SOURCE: computed, outage length analysed
b.t_lead = 10;                      % [s] ASSUMPTION: lead-in from hover to the case trajectory before t_loss (GNSS on)

% --- wind -----------------------------------------------------------------------
b.dwdt = [0.005 0.01 0.05];         % [m/s^2] SOURCE: user, stationary std of the wind rate
b.dwdt_decision = 0.01;             % [m/s^2] SOURCE: user criterion, decision case
b.tau_wd = 100;                     % [s] ASSUMPTION: user, correlation time of the wind rate
b.tau_wd_sens = [30 300];           % [s] SOURCE: user, sensitivity on tau_wd at the decision case
b.w_mean = p.wind.mean_speed*[cos(p.wind.mean_dir); sin(p.wind.mean_dir); 0];   % [m/s] SOURCE: computed, Phase 2 mean wind (7 m/s toward 30 deg)
[~, r_w] = mil_low_altitude(p.wind.altitude, p.wind.mil);   % MIL-F-8785C sigma_w/sigma_u, h in ft (erratum 2026-10-29: was evaluated in m)
b.gust_sigma = [p.proto2d.gust.sigma*[1; 1]; ...
    p.wind.sigma_u*r_w];   % [m/s] SOURCE: computed, Phase 2 OU gust (N, E); vertical from MIL-F-8785C sigma_w/sigma_u at p.wind.altitude
b.gust_tau = [p.proto2d.gust.tau*[1; 1]; p.wind.altitude/p.proto2d.gust.V];   % [s] SOURCE: computed, Phase 2 tau (N, E); vertical L_w/V, L_w = h (MIL-F-8785C)

% --- sensors and noise ------------------------------------------------------------
b.mag_field = 'hanoi';              % [-] SOURCE: computed, Hanoi field of TWS_PARAMS (WMM2025)
b.B = tws_mag(t, b.mag_field);      % [-] SOURCE: computed, unit field (NED)
b.mag_density = p.mag.heading_noise/sqrt(p.mag.rate);   % [1/sqrt(Hz)] SOURCE: computed from p.mag.heading_noise and p.mag.rate
b.mag_acc = 2*d2r;                  % [rad] ASSUMPTION: baseline heading accuracy, fixed in decision_criterion.md
b.mag_acc_sweep = [0.5 1 2 5]*d2r;  % [rad] SOURCE: user, M5
b.mag_cos_dip = sqrt(b.B(1)^2 + b.B(2)^2);   % [-] SOURCE: computed, horizontal part of the unit field; b_m per-axis std = heading accuracy x this (BND_PCRB)
b.acc_density = sqrt(p.imu.acc.noise_density^2 + e.acc_model_sigma^2*p.sim.dt_filter);   % [m/s^2/sqrt(Hz)] SOURCE: computed, white accelerometer error of the Phase 2 filter (noise + model error per sample)
b.drag_scale_sigma = p.drag.est_rel_error/sqrt(3);    % [-] SOURCE: computed, std of the uniform +/-15% drag mismatch (Phase 2)
b.gyro_density = p.imu.gyro.noise_density;            % [rad/s/sqrt(Hz)] SOURCE: computed, = ICM Table 1
b.q_v = e.q_v;                      % [m/s^2/sqrt(Hz)] SOURCE: computed, Phase 2 velocity process noise (thrust and model)
b.q_ba = e.q_ba;                    % [m/s^2/sqrt(s)] SOURCE: computed, Phase 2 accelerometer bias random walk
b.q_bg = e.q_bg;                    % [rad/s/sqrt(s)] SOURCE: computed, Phase 2 gyro bias random walk
b.baro_density = p.baro.noise/sqrt(p.baro.rate);      % [m/sqrt(Hz)] SOURCE: computed from p.baro.noise and p.baro.rate
b.gnss_every = round(1/(p.gnss.rate*b.dt));           % [-] SOURCE: computed, GNSS every 1/rate (5 Hz)
b.gnss_white = p.gnss.sigma_white;  % [m] SOURCE: computed, = p.gnss.sigma_white (horizontal, per fix)
b.gnss_white_v = 1.5*p.gnss.sigma_white;   % [m] ASSUMPTION: GNSS vertical about 1.5 x horizontal
b.gnss_gm = p.gnss.sigma_h;         % [m] SOURCE: computed, = p.gnss.sigma_h (horizontal Gauss-Markov error)
b.gnss_tau = p.gnss.gm_tau;         % [s] SOURCE: computed, = p.gnss.gm_tau

% --- W mechanisms -----------------------------------------------------------------
b.uplink_sigma = [0.2 0.5 1.0];     % [m/s] SOURCE: user, W2 ground-station wind accuracy
b.uplink_every = round(1/b.dt);     % [-] SOURCE: user, W2 at 1 Hz
b.uplink_fc = 0.05;                 % [Hz] SOURCE: user, W2 decorrelation above 0.05 Hz
b.uplink_extra = b.gust_sigma(1)*sqrt(1 - (2/pi)*atan(2*pi*b.uplink_fc*b.gust_tau(1)));   % [m/s] SOURCE: computed, OU gust std above uplink_fc (two-sided PSD 2 sigma^2 tau/(1 + (2 pi f tau)^2)), added to the uplink noise
b.forecast_sigma = 0.02;            % [m/s^2] SOURCE: user, W3 wind-rate prior
b.prior_sweep = logspace(-4, -1, 25);   % [m/s^2] ASSUMPTION: numerical, wind-rate prior errors for the 1 / 3 mrad thresholds

% --- initial uncertainty at t = 0 (GNSS phase starts) -------------------------------
b.sig0.p = 2;                       % [m] ASSUMPTION: before the first GNSS fixes
b.sig0.v = e.sig0_v;                % [m/s] SOURCE: computed, = Phase 2 sig0_v
b.sig0.tilt = 2*d2r;                % [rad] ASSUMPTION: levelling before take-off
b.sig0.yaw = 5*d2r;                 % [rad] ASSUMPTION: initial heading
b.sig0.ba = [sqrt((p.imu.acc.bias_bound^2 + (p.imu.acc.cross_axis_bound*p.g)^2)/3)*[1; 1]; ...
    p.imu.acc.bias_bound/sqrt(3)];  % [m/s^2] SOURCE: computed, Phase 2 rule (bias + cross-axis response, uniform) for x, y; bias for z
b.sig0.bg = p.imu.gyro.bias_bound/sqrt(3);   % [rad/s] SOURCE: computed, uniform ICM bound
b.sig0.wm = e.sig0_wbar;            % [m/s] SOURCE: computed, = Phase 2 sig0_wbar

% --- numerics -----------------------------------------------------------------------
b.jac_eps = 1e-20;                  % [-] ASSUMPTION: numerical, complex step of the error-state Jacobians (BND_LIN); exact to rounding for any small step
b.null_tol = 1e-12;                 % [-] ASSUMPTION: numerical, scaled Gramian eigenvalue / largest below this = unobservable
b.line_tol = 1e-3;                  % [-] ASSUMPTION: numerical, smallest component written in a null direction
b.exact_null_tol = 1e-15;           % [-] ASSUMPTION: numerical, as TWS crlb_null_tol, for the Gramian tilt bound (excitation index)
b.leak_tol = t.crlb_leak_tol;       % [-] SOURCE: computed, = TWS crlb_leak_tol: tilt share along exact zeros above this = not separable
b.trim_tol = 1e-12;                 % [-] ASSUMPTION: numerical, trim iteration stops when the change of R is below this
b.trim_maxit = 200;                 % [-] ASSUMPTION: numerical, largest number of trim iterations

% --- feasibility (user criterion) and trajectories -----------------------------------
b.feas.vert = 1;                    % [m] SOURCE: user criterion, vertical excursion
b.feas.bank = 30*d2r;               % [rad] SOURCE: user criterion, bank angle
b.feas.acc = 3;                     % [m/s^2] SOURCE: user criterion, acceleration
b.class.strong = 3e-3;              % [rad] SOURCE: user criterion, STRONG
b.class.useful = 10e-3;             % [rad] SOURCE: user criterion, USEFUL

b.traj.V = 5;                       % [m/s] SOURCE: user, circle at 5 m/s; used for every path
b.traj.R = 20;                      % [m] SOURCE: user, circle radius
b.traj.course0 = 0;                 % [rad] ASSUMPTION: paths start toward North (30 deg off the wind, as Phase 2 psi0)
b.traj.fig8_smooth = 4;             % [-] ASSUMPTION: tanh sharpness of the curvature sign change of the figure-eight
b.traj.aggr_dV = 2;                 % [m/s] ASSUMPTION: aggressive curve, speed 5 +/- 2 m/s
b.traj.aggr_TV = 20;                % [s] ASSUMPTION: aggressive curve, speed period
b.traj.aggr_rate = 0.4;             % [rad/s] ASSUMPTION: aggressive curve, peak course rate (|a| <= 2.9 m/s^2)
b.traj.aggr_Tc = 16;                % [s] ASSUMPTION: aggressive curve, course-rate period
b.traj.sg_V = 4;                    % [m/s] SOURCE: computed, M1 cruise = 2 m/s^2 x 2 s
b.traj.sg_acc = 2;                  % [m/s^2] SOURCE: user, M1
b.traj.sg_T = 2;                    % [s] SOURCE: user, M1
b.traj.sg_period = 10;              % [s] SOURCE: user, M1
b.traj.smooth = 0.25;               % [s] ASSUMPTION: rise time of the smoothed acceleration steps (M1, M3)
b.traj.sweep_T = [30 60];           % [s] SOURCE: user, M2 sweep durations
b.traj.sweep_amp = p.yaw.amp;       % [rad] SOURCE: computed, = p.yaw.amp (+/-180 deg)
b.traj.sweep_rate = p.yaw.rate;     % [rad/s] SOURCE: computed, = p.yaw.rate (30 deg/s)
b.traj.ex_angle = [10 20]*d2r;      % [rad] SOURCE: user, M3 excursions
b.traj.ex_hold = 2;                 % [s] ASSUMPTION: M3, +theta 2 s, -theta 4 s, +theta 2 s (zero net velocity), pitch then roll
b.traj.ob_out = 30;                 % [s] ASSUMPTION: E, outbound leg after t_loss
b.traj.ob_R = 10;                   % [m] ASSUMPTION: E, radius of the 180 deg turn (2.5 m/s^2 at 5 m/s)
end
