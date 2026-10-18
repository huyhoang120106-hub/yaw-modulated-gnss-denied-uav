function w = wp1b_params(p)
%WP1B_PARAMS Settings of WP1b, position PCRB (analysis/decision_criterion_wp1b.md).
%   w = WP1B_PARAMS(p), p = params_default(). w.b is the WP1 setting (BND_PARAMS),
%   unchanged; the fields below are the WP1b additions. Every value carries
%   SOURCE / ASSUMPTION / NO_SOURCE as in config/params_default.m.
w.b = bnd_params(p);                % SOURCE: computed, WP1 settings and baseline (decision_criterion.md)
b = w.b;                            % SOURCE: computed, short name

% --- criterion -----------------------------------------------------------------------
w.T_class = 60;                     % [s] SOURCE: user criterion, class read at t_loss + 60 s
w.T_report = [60 120];              % [s] SOURCE: user, position PCRB at t_loss + 60 and + 120 s
w.class.strong = 15;                % [m] SOURCE: user criterion, STRONG
w.class.useful = 30;                % [m] SOURCE: user criterion, USEFUL

% --- case 1: gyro thermal drift ---------------------------------------------------------
w.qbg_scale = [1 0.25 0.1];         % [-] ASSUMPTION: user, residual after on-chip temperature compensation (not sourced)

% --- case 2: feasible heading excitation --------------------------------------------------
w.traj_V = [4.5 4 3.5 3 2.5 2];     % [m/s] SOURCE: decision_criterion_wp1b.md, speed grid of the circle / figure-eight search
w.traj_R = [20 30 40];              % [m] SOURCE: decision_criterion_wp1b.md, radius grid
w.sweep_T_persistent = 120;         % [s] SOURCE: decision_criterion_wp1b.md, M2-120 reference (sweep over the whole outage)

% --- cases 3, 4: uplink and range -----------------------------------------------------------
w.uplink_sigma = b.uplink_sigma;    % [m/s] SOURCE: user, = WP1 W2 accuracies
w.range = [0 100 300 1000];         % [m] SOURCE: user, station distance (0 = WP1 W2)
w.coh_a = 8;                        % [-] ASSUMPTION: Davenport exponential coherence decay constant, inside the 7-12 range quoted for horizontal separation
w.coh_U = norm(b.w_mean);           % [m/s] SOURCE: computed, mean wind speed (7 m/s)
w.uplink_dt = b.uplink_every*b.dt;  % [s] SOURCE: computed, uplink period (1 s)
w.range_tau = b.gust_tau(1);        % [s] ASSUMPTION: correlation time of the station-vehicle wind difference = horizontal gust tau (16.6 s)
w.range_nf = 4000;                  % [-] ASSUMPTION: numerical, frequency points of the coherence integral
end
