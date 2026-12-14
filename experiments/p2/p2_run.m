function p2_run(part, nparts, tag, cls, seeds, cfg)
%P2_RUN Stage P2 mission flights (analysis/staged/P2_criteria.md), one file per seed.
%   P2_RUN(part, nparts, tag, cls, seeds, cfg): seeds(part:nparts:end); cls 'light' (MoTUS
%   20 Hz, calibration/dev days of data/motus_days.csv) or 'moderate' (Dryden driven by the
%   WFIP2 b0 calibration moderate records, results/p2/wfip2_cal_moderate.csv); cfg fields
%   override the mission defaults below (v, W, T_cal, return_mode, ...). Writes
%   results/p2/<tag>_<cls>_<seed>.mat; existing files are skipped (resume).
root = add_project_paths();
for d = {'wpr', 'wps', 'wpn', 'wpt', 'wpc2', 'wpc3'}
    addpath(fullfile(root, 'experiments', d{1}));
end
p = params_default();
w = wpr_params(p);
n = wpn_params(p);
c0 = sk8_px4_params(p);
variant = '';
if nargin > 5 && isfield(cfg, 'variant')
    variant = cfg.variant;
    cfg = rmfield(cfg, 'variant');
end
c = c0;
if strcmp(variant, 'head_3')
    c.mag.heading_noise = c.mag.heading_set(3);   % stage B1c (as stage 5 head_3): truth and E0's R
end
[p, w] = wpn_sk8px4(p, w, c, 'WORST');
opt = wpn_e0_std(struct('methods', {{'N2'}}, 'drag_u', NaN), c0, n);   % E0-std, frozen at 87b4e69
switch variant
    case 'Dm'
        opt.drag_u = -1;                % stage B1d: estimator D2 = truth x 0.85
    case 'Dp'
        opt.drag_u = 1;                 % stage B1e: estimator D2 = truth x 1.15
    case 'lin_drag'
        opt.truth_drag = 'linear';      % stage B1b
    case 'kd'
        opt = wpn_e0_kd(opt);           % stage C1 / E3: E0-kd (drag scale released at detection)
    case 'cons13'
        opt = wpn_e0_cons(opt, 1.3);    % stage C2: E0-std with D2 x 1.3 (E1b's benign over-estimate)
    case 'cons15'
        opt = wpn_e0_cons(opt, 1.5);    % stage C2: D2 x 1.5 (about E0-kd's entry k_d, C1)
end
M = struct('v', 5, ...             % [m/s] DESIGN main path speed (= PX4 MPC_XY_CRUISE default)
    'tilt_max', tan(pi/4), ...     % [-] SOURCE: PX4 MPC_TILTMAX_AIR default 45 deg (criteria rev. 2)
    'W', [20 50], 'T_cal', [20 40], ...   % [m], [s] criteria
    'horizon', 300, ...            % [s] criteria, branch cut after the entry
    'T_extra', 450, ...            % [s] NUMERIC: noise drawn for t_loss_max + this
    'va_max', 14.7, ...            % [m/s] criteria rev. 1, v_max airspeed
    'tol', 2, 'grid', 10, 'return_mode', 'bisect', 'oracles', true, ...
    'reenter_max', 30);            % [s] NUMERIC: time allowed to reach the edge after the ramp
if nargin > 5 && isfield(cfg, 'env')
    opt.env = cfg.env;              % stage ENV: estimator bank + truth control (PLAN_ENV.md)
    cfg = rmfield(cfg, 'env');
end
if nargin > 5
    f = fieldnames(cfg);
    for i = 1:numel(f)
        M.(f{i}) = cfg.(f{i});
    end
end
if isfield(M, 'shadow') && isequal(M.shadow, true)
    % stage A1d: the A1c filter (d) as a shadow estimator (A1d_criteria.md)
    addpath(fullfile(root, 'bound'));
    Ps = a1b_params(p, c0, n, M.v, [0; 0], p.wind.sigma_u);
    Ps.dt = 4*p.sim.dt_filter;          % NUMERIC: 50 Hz shadow step (criteria)
    Ps.V_gust = max(p.wind.mean_speed, n.V_min);
    Ps.scale_on = 1;
    D = wpn_dryden2(10, Ps.dt, Ps.sigma, Ps.L);
    Ps.P0(13:15, 13:15) = D.P0;
    M.shadow = struct('base', Ps, 'consider', [18 19 22:25], 't_s', 60, ...
        'control', isfield(M, 'shadow_control') && M.shadow_control, ...   % A1e: in the loop
        'e0_drag', isfield(M, 'e0_drag') && M.e0_drag);                    % B1: E0's drag model
    if isfield(M, 'relin')
        M.shadow.relin = M.relin;       % stage B1-diag: 'loss' | 'nl'
        M.shadow.T_rl = 1;              % [s] NUMERIC: operating-point refresh period (criteria)
    end
    if isfield(M, 'mixed_filter') && M.mixed_filter
        % stage B1g (B1g_criteria.md): mixed drag law, D1 and D2 estimated
        M.shadow.mixed = struct('share', [0.80; 0.75], ...   % SOURCE: B2a D5 medians at V_ref (B2a.md)
            'V_ref', 10, ...                                  % [m/s] SOURCE: B2a D5 speed
            'rD1', 0.25, 'rD2', 0.55);                        % RANGE: B2a IQR ends x (1 +/- 0.15) within 2 sigma
        M.shadow.consider = 22:25;      % accelerometer scale only; delta D1, delta D2 estimated
    end
    if isfield(M, 'law_linear') && M.law_linear
        M.shadow.base.D1 = p.drag.linear_fit.D1(1:2, 1:2);   % stage B1-diag V3 (oracle): truth's linear law
    end
end
if isfield(M, 'truth_share')
    opt.truth_drag = struct('share', M.truth_share, 'V_ref', 10);   % stage B1g truth (V_ref: B2a D5)
end
opt.mission = M;
switch cls
    case 'light'
        T = textscan(fileread(fullfile(root, 'data', 'motus_days.csv')), '%s %s %f %f %f %f %f %s', ...
            'Delimiter', ',', 'HeaderLines', 1);
        dd = T{1}(strncmp(T{8}, 'calibration', 11));
        mf = fullfile(root, 'results', 'wpn_motus');
        opt.wind_data = wpn_wind_data(cellfun(@(x) fullfile(mf, ['motus_' x '_anem7.csv']), dd, 'UniformOutput', false));
    case {'moderate', 'strong'}
        % strong (stage B1h): WFIP2 cal/dev records with 15-min mean >= 12.41 m/s
        T = textscan(fileread(fullfile(root, 'results', 'p2', ['wfip2_cal_' cls '.csv'])), '%s %f %f %f', 'Delimiter', ',');
        [days, ~, ix] = unique(T{1});
        rec = cell(numel(days), 1);
        for i = 1:numel(days)
            rec{i} = [T{2}(ix == i), T{3}(ix == i)*pi/180, T{4}(ix == i)];
        end
        opt.wind_stats = struct('days', {days}, 'rec', {rec});
    otherwise
        error('p2_run:cls', 'Unknown class %s.', cls);
end
seeds = seeds(part:nparts:end);
for sd = seeds(:).'
    f = fullfile(root, 'results', 'p2', sprintf('%s_%s_%d.mat', tag, cls, sd));
    if exist(f, 'file')
        continue;
    end
    t0 = tic;
    r = wpn_simulate(p, w, n, sd, 'test', opt);
    r.wall = toc(t0);
    r.cls = cls;
    r.cfg = M;
    save(f, 'r', '-v7');
    fprintf('p2 %s %s seed %d: %.0f s\n', tag, cls, sd, r.wall);
end
end
