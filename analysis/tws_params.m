function t = tws_params(p)
%TWS_PARAMS Settings of the tilt-wind separation analysis (analysis/tilt_wind_sep.md).
%   t = TWS_PARAMS(p), p = params_default(). Observability only: no Monte
%   Carlo, no estimator, Gate 2 and its thresholds untouched. Every value
%   carries SOURCE / ASSUMPTION / NO_SOURCE as in config/params_default.m.
%
%   Model: Phase 1 drag-aided INS (OBS_F, OBS_H; p, v, q, b_a, b_g, w) at the
%   Phase 1 hover point, measured by accelerometer, barometer, q'q and
%   optionally the 3-D magnetometer; gyro reading and thrust are known inputs.
%   Two wind models: 'const' (Phase 1, w' = 0) and 'ramp' (w' = wd, wd' = 0,
%   three more states: the simplest wind that drifts, the mechanism found in
%   Phase 2). Manoeuvres T1-T4 combine a constant or modulated thrust
%   T(t) = T_trim (1 + a sin(2 pi f t)) with a fixed heading or the Phase 1
%   alternating sweep (+/-p.yaw.amp at p.yaw.rate).
d2r = pi/180;                       % [rad/deg] SOURCE: definition of the degree

% Magnetic field, unit vector in NED from dip I and declination D:
% B = [cos I cos D; cos I sin D; sin I].
t.mag_hanoi.dip = 32.17*d2r;        % [rad] SOURCE: WMM2025 (NOAA/NCEI, coefficients of 11/13/2024) at 21.028 N, 105.854 E, h = 0, 2026.8
t.mag_hanoi.dec = -1.75*d2r;        % [rad] SOURCE: WMM2025, same point and date
t.mag_60.dip = 60*d2r;              % [rad] SOURCE: user (2026-10-14), second dip case
t.mag_60.dec = t.mag_hanoi.dec;     % [rad] ASSUMPTION: Hanoi declination kept, only the dip changes
t.sensor_sets = {'none', 'hanoi', '60'};   % SOURCE: user (2026-10-14), without / with the 3-D magnetometer (two dips)

t.wind_models = {'const', 'ramp'};  % ASSUMPTION: 'const' as specified (Phase 1); 'ramp' adds the drifting wind of Phase 2
t.wd0 = [0.013; -0.017; 0.007];     % [m/s^2] ASSUMPTION: distinct non-special wind rate for the point-wise Lie test (van Breugel, CDC 2021)

t.mod_a = 0.1;                      % [-] SOURCE: user (2026-10-14), thrust modulation depth (smaller of 0.1, 0.2)
t.mod_f = 0.5;                      % [Hz] SOURCE: user (2026-10-14), middle of 0.2, 0.5, 1 Hz
t.mod_phase = 0.7;                  % [rad] ASSUMPTION: non-special phase of the point-wise Lie test (s = sin, c = cos both nonzero)
t.cost_a = [0.1 0.2];               % [-] SOURCE: user (2026-10-14), depths for the vertical displacement table
t.cost_f = [0.2 0.5 1];             % [Hz] SOURCE: user (2026-10-14), frequencies for the vertical displacement table
t.lie_yaw_rate = p.yaw.rate;        % [rad/s] SOURCE: computed, = p.yaw.rate (30 deg/s), body rate of the sweep in the point-wise test

% Point-wise Lie test (TWS_LIE). Orders 0..K: the rank stops growing by order 4
% in every case, K = 9 shows it. The test is made at wd = 0 (the vehicle in a
% steady wind; only the manoeuvre excites) and repeated at t.wd0 (generic point).
% Drag models: p.analysis.drag(1) (CB quadratic, x ~= y, the truth) and
% p.analysis.drag(2) (x = y): with x = y a yaw about the thrust axis keeps the
% hover trim, as the trimmed sweep of the Gramian does; with x ~= y a constant
% body rate at a fixed tilt does not (the vehicle starts to drift).
t.lie_order = 9;                    % [-] ASSUMPTION: numerical, see above
t.lie_row_tol = 1e-12;              % [-] ASSUMPTION: numerical, row norm / largest below this = roundoff of a zero row
t.lie_rank_tol = p.analysis.rank_tol;   % [-] SOURCE: computed, = p.analysis.rank_tol (Phase 1)
t.lie_drag = [1 2];                 % [-] SOURCE: computed, indices into p.analysis.drag (truth x ~= y, symmetric x = y)

% Strength of the Gramian directions: Cramer-Rao bound of tilt over t.gram_T
% with white sensor noise only (no turbulence), from the noise densities below.
t.noise.acc = p.imu.acc.noise_density;               % [m/s^2/sqrt(Hz)] SOURCE: computed, = p.imu.acc.noise_density (ICM Table 2)
t.noise.baro = p.baro.noise/sqrt(p.baro.rate);       % [m/sqrt(Hz)] SOURCE: computed from p.baro.noise and p.baro.rate
t.noise.mag = p.mag.heading_noise/sqrt(p.mag.rate);  % [1/sqrt(Hz)] SOURCE: computed from p.mag.heading_noise and p.mag.rate (unit field)
t.noise.qnorm = p.analysis.gramian.y_sigma.qnorm;    % [1/sqrt(Hz)] SOURCE: computed, = Phase 1 scale of the q'q pseudo-measurement
t.crlb_unbounded = 1;               % [rad] ASSUMPTION: a tilt bound above 1 rad is reported as not separable
t.crlb_null_tol = 1e-15;            % [-] ASSUMPTION: numerical, information / largest below this = exact zero (structural zeros <= 1e-16, weakest real direction >= 8e-15 in all cases)
t.crlb_leak_tol = 1e-6;             % [-] ASSUMPTION: numerical, tilt share along exact zeros above this = not separable (found: <= 3e-9 roundoff or >= 2e-2 real)
t.sweep_case = 4;                   % [-] ASSUMPTION: T4 (both excitations), the strongest case, swept over t.cost_a x t.cost_f
t.sweep_wind = 'ramp';              % [-] ASSUMPTION: the drifting wind, where the tilt-wind question arises

% Gust check of the modulation signal (analytic, no simulation): Phase 2 OU gust
% per horizontal axis, one-sided PSD G(f) = 4 sigma^2 tau/(1 + (2 pi f tau)^2).
t.gust_sigma = p.proto2d.gust.sigma;   % [m/s] SOURCE: computed, = Phase 2 truth gust (p.wind.sigma_u)
t.gust_tau = p.proto2d.gust.tau;       % [s] SOURCE: computed, = Phase 2 truth gust (L_u/V)

t.cases(1) = struct('name', 'T1', 'desc', 'constant thrust, fixed yaw', 'sweep', false, 'modulated', false);   % SOURCE: user (2026-10-14)
t.cases(2) = struct('name', 'T2', 'desc', 'constant thrust, yaw sweep', 'sweep', true, 'modulated', false);    % SOURCE: user (2026-10-14)
t.cases(3) = struct('name', 'T3', 'desc', 'modulated thrust, fixed yaw', 'sweep', false, 'modulated', true);   % SOURCE: user (2026-10-14)
t.cases(4) = struct('name', 'T4', 'desc', 'modulated thrust, yaw sweep', 'sweep', true, 'modulated', true);    % SOURCE: user (2026-10-14)

% Gramian along the manoeuvre: one sweep period 4 Psi/omega (24 s), the
% Phase 1 step, perturbation, output scales and eigenvalue threshold.
t.gram_T = 4*p.yaw.amp/p.yaw.rate; % [s] SOURCE: computed, one +/-180 deg sweep period at 30 deg/s
t.gram_dt = p.analysis.gramian.dt;  % [s] SOURCE: computed, = p.analysis.gramian.dt (Phase 1)
t.gram_eps = p.analysis.gramian.eps;   % [-] SOURCE: computed, = p.analysis.gramian.eps (Phase 1)
t.gram_null_tol = p.analysis.gramian.null_tol;   % [-] SOURCE: computed, = p.analysis.gramian.null_tol (Phase 1)
t.null_tol = 1e-3;                  % [-] ASSUMPTION: numerical, |component| of a unit null vector below this = state not involved
end
