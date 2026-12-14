function err_run(part, nparts, tag, seeds, cfg)
%ERR_RUN Stage R0 / E1 (ERR) 2D flights, one file per seed: results/err/<tag>_<seed>.mat.
%   cfg: speed, sigma [m/s] (steady mean + Dryden), dT (truth thermal ramp after t_loss, degC),
%   sweep (true: alternating yaw from detection), amp, rate (sweep design; default p.yaw).
%   S0 branch, v = 5 m/s, W [20 50], horizon 300 s, E0-std in the loop. Resumable.
root = add_project_paths();
for d = {'wpr', 'wps', 'wpn', 'wpt', 'wpc2', 'wpc3'}
    addpath(fullfile(root, 'experiments', d{1}));
end
p = params_default();
w = wpr_params(p);
n = wpn_params(p);
c0 = sk8_px4_params(p);
[p, w] = wpn_sk8px4(p, w, c0, 'WORST');
opt = wpn_e0_std(struct('methods', {{'N2'}}, 'drag_u', NaN), c0, n);   % E0-std, frozen at 87b4e69
opt.wind_det = struct('speed', cfg.speed, 'sigma', cfg.sigma, 'sigma_floor', 0.1);   % NUMERIC floor (R0 criteria)
opt.dT_truth = cfg.dT;
M = struct('v', 5, 'tilt_max', tan(pi/4), 'W', [20 50], 'T_cal', 40, 'horizon', 300, 'T_extra', 450, ...
    'va_max', 14.7, 'tol', 2, 'grid', 10, 'return_mode', 'none', 'oracles', false, 'reenter_max', 30, ...
    'shadow_only', true);
if isfield(cfg, 'sweep') && cfg.sweep
    amp = p.yaw.amp;
    rate = p.yaw.rate;
    if isfield(cfg, 'amp')
        amp = cfg.amp;
    end
    if isfield(cfg, 'rate')
        rate = cfg.rate;
    end
    M.post_sweep = struct('delay', 0, 'amp', amp, 'rate', rate);
end
opt.mission = M;
od = fullfile(root, 'results', 'err');
if ~exist(od, 'dir')
    mkdir(od);
end
for sd = seeds(part:nparts:end)
    f = fullfile(od, sprintf('%s_%d.mat', tag, sd));
    if exist(f, 'file')
        continue;
    end
    t0 = tic;
    r = wpn_simulate(p, w, n, sd, 'test', opt);
    r.wall = toc(t0);
    r.cfg = cfg;
    save(f, 'r', '-v7');
    fprintf('err %s seed %d: %.0f s\n', tag, sd, r.wall);
end
end
