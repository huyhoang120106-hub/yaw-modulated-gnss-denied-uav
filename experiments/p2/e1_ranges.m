function G = e1_ranges()
%E1_RANGES Stage E1 factor ranges and settings (analysis/staged/err/E1_criteria.md, factor table).
G.speed = [0.5 6];        % [m/s] RANGE: light wind, Beaufort 1-3 up to the 3/4 boundary (WMO Beaufort scale)
G.sigma = [0 0.7];        % [m/s] RANGE: 0 to MIL-F-8785C low-altitude sigma_u at 20 m for W20 ~ 4 m/s
G.models = {'dryden', 'vonkarman'};   % RANGE: both MIL-F-8785C / MIL-HDBK-1797 forms
G.forms = {'steady', 'ramp', 'gust'}; % RANGE: deterministic forms (advisor scope: non-random wind)
G.dT = [0 5];             % [degC] RANGE: thermal change after the loss (ICM-20689 tempco, R0 levels 2 / 5)
G.drag_u = [-2 2];        % RANGE: filter D2 = truth x (1 + 0.15 u): +/- 30 % drag-magnitude error
G.share = [0 0.9];        % RANGE: truth linear-drag share at V_ref (CB quadratic 0; B2a PX4 0.75-0.80)
G.V_ref = 10;             % [m/s] SOURCE: B2a D5 airspeed (analysis/staged/B2a.md), as B1g
G.L_scale = [0.5 2];      % RANGE: truth turbulence length / MIL-F-8785C L (log-uniform)
G.ramp_t0 = [0 120];      % [s] RANGE: ramp start after t_loss
G.ramp_T = [30 180];      % [s] RANGE: ramp duration
G.ramp_dw = [0.5 2];      % [m/s] RANGE: ramp change of the mean
G.gust_A = [1 3];         % [m/s] RANGE: 1 - cos gust peak
G.gust_d = [25 150];      % [m] RANGE: 1 - cos gust total length
G.gust_t0 = [0 150];      % [s] RANGE: gust start after t_loss
G.fs = 10;                % [Hz] NUMERIC: truth wind series rate (linear interpolation in the truth step)
G.n_tau = 100;            % NUMERIC: generated turbulence length >= 100 L / V
G.seed_offset = 500000;   % NUMERIC: wind stream = rand_stream(seed + offset), independent of the flight draws
G.sigma_floor = 0.1;      % [m/s] NUMERIC: filter gust-model floor (as R0)
G.floor_L = 5;            % [m] CHECK: L* floor in the ratio (as R0)
G.policies = {'fixed', 'sA', 'sB'};
G.sweep.sA = [pi, pi/6];        % [rad, rad/s] SOURCE: PLAN.md alternating sweep +/-180 deg at 30 deg/s
G.sweep.sB = [pi/2, pi/4];      % [rad, rad/s] SOURCE: theory_spectral.md P2; 45 deg/s = PX4 MPC_YAWRAUTO_MAX default
G.sweep.sC = [pi, pi/4];        % [rad, rad/s] SOURCE: theory_fisher.md grid optimum (stage E3; not an E1 policy)
end
