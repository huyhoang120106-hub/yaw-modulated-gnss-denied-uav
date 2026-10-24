function s = wps_params(p, w)
%WPS_PARAMS Settings of WP-S (random unknown t_loss, realistic sweep policies).
%   s = WPS_PARAMS(p, w), p = params_default(), w = WPR_PARAMS(p). Criterion fixed
%   before any result in analysis/decision_criterion_wps.md. Every value carries
%   SOURCE / ASSUMPTION / NO_SOURCE (PARAM_SOURCE_TAGS). s.t = WPT_PARAMS (cells,
%   IMU levels, k(t) settings). The policies are listed by WPS_POLICIES(s).
d2r = pi/180;                       % [rad/deg] SOURCE: definition of the degree
s.t = wpt_params(p, w);             % SOURCE: computed, WP-T settings (9 cells, IMU levels, WP-C3 k(t) settings)
c2 = wpc2_params(p, w);             % SOURCE: computed, WP-C2 settings (H1 sweep lead)

% --- common setup ------------------------------------------------------------------
s.seeds = 70001:70200;              % [-] SOURCE: user, 200 paired seeds (Parts A, B)
s.sigma = 1.5;                      % [m/s] SOURCE: user, sigma_u = 1.5 m/s (Parts A, B)
s.levels = {'G1', 'G2'};            % SOURCE: user, IMU levels G1 and G2 (Parts A, B)
s.t_loss_range = [120 600];         % [s] SOURCE: user, t_loss uniform in [120, 600] s of flight
s.outage = p.outage.duration;       % [s] SOURCE: computed, 120 s after t_loss (= params_default)
s.t_draw = s.t_loss_range(2) + s.outage;   % [s] SOURCE: computed, noise drawn for the longest flight (720 s)
s.gnss_dt = 1/p.gnss.rate;          % [s] SOURCE: computed, GNSS epochs (0.2 s): loss detected at the first missing fix
s.log_tau = 0:120;                  % [s] SOURCE: criterion file, 1 s log over the outage (as WP-C3)
s.full_tau = [0 60 120];            % [s] SOURCE: criterion file, full states logged at t_loss, + 60 s, + 120 s
s.t_eval = w.t_eval;                % [s] SOURCE: user, error at t_loss + 60 s and + 120 s
s.boot_n = 2000;                    % [-] SOURCE: criterion file, bootstrap resamples (as WP-T3)
s.boot_seed = 1;                    % [-] SOURCE: criterion file, bootstrap seed (as WP-T3)

% --- Part A: policies -------------------------------------------------------------
s.yaw_amp = p.yaw.amp;              % [rad] SOURCE: user, +/-180 deg sweeps (= p.yaw.amp)
s.yaw_rate = p.yaw.rate;            % [rad/s] SOURCE: user, 30 deg/s sweeps (= p.yaw.rate)
s.p2_T = [60 120 300];              % [s] SOURCE: user, P2 one cycle every T
s.p3_rate = 10*d2r;                 % [rad/s] SOURCE: user, P3 slow alternating rotation at 10 deg/s
s.p4_L = [5 15 30];                 % [s] SOURCE: user, P4 warning L s before the loss
s.h1_lead = c2.pre_sweep_periods*c2.sweep_period;   % [s] SOURCE: computed, H1 sweeps from t_loss - 48 s (WP-C2)
s.J_zz = p.uav.J(3, 3);             % [kg m^2] SOURCE: computed, params_default J (ASSUMPTION frame geometry), yaw energy proxy
s.since_bins = [0 30 60 120 300];   % [s] SOURCE: criterion file, bins of the time since the last sweep
s.candidates = {'P0', 'P1', 'P2_60', 'P2_120', 'P2_300', 'P3', 'P4_5', 'P4_15', 'P4_30'};   % SOURCE: criterion file, realistic policies (H1 excluded)
s.candidates_b = {'P2_60', 'P2_120', 'P2_300', 'P3', 'P4_5', 'P4_15', 'P4_30'};          % SOURCE: user, Part B "best of P2-P4"
s.score_est = 'A1';                 % SOURCE: criterion file, the policy score is A1's median error at 120 s

% --- Part B: magnetometer ---------------------------------------------------------
s.mag_delta = [0.5 2]*d2r;          % [rad] SOURCE: user, disturbance 0.5 and 2 deg
s.mag_sigma = p.mag.heading_noise*cos(p.mag.inclination);   % [-] ASSUMPTION: per-axis noise (unit field) giving the 0.5 deg heading noise of the horizontal field
s.mag_eps = 1e-6;                   % [rad] ASSUMPTION: numerical, central-difference step of the 3-axis Jacobian
s.b_names = {'E0', 'E0on', 'A1', 'A1on'};   % SOURCE: criterion file, E0 (in the loop, OFF) and the replays

% --- Part E: landing recalibration (analysis/decision_criterion_wps_E.md) ----------
s.land_after = [20 40];             % [s] SOURCE: user, landing at t_loss + 20 s and + 40 s
s.land_dur = 10;                    % [s] SOURCE: user, 10 s on the ground
s.land_Ts = w.T_ramp;               % [s] SOURCE: criterion file E, stop over 5 s (mirror of the path take-off ramp)
s.tau_contact = 0.1;                % [s] ASSUMPTION: tilt relaxation to the level ground on contact
s.zupt_sigma = 0.02;                % [m/s] ASSUMPTION: zero-velocity update noise per axis

% --- Part C: overbound with the chosen policy ---------------------------------------
s.dev_seeds = 70201:70500;          % [-] SOURCE: user, 300 development seeds
s.fresh_seeds = 70501:70700;        % [-] SOURCE: user, 200 new fresh seeds
s.q = 0.975;                        % [-] SOURCE: user, 97.5% quantile (WP-T3 procedure)
s.q_conf = 0.95;                    % [-] SOURCE: criterion file, one-sided 95% bound (WP-T3)
s.rank = wpt2_rank(numel(s.dev_seeds), s.q, s.q_conf);   % [-] SOURCE: computed, 298 of 300
end
