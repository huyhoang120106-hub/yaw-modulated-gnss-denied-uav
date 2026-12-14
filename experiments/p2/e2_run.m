function e2_run(part, nparts, set, D, A)
%E2_RUN Stage E2 (analysis/staged/err/E2_criteria.md) flights: every condition of D (E1_DESIGN)
%   under every arm of E2_ARMS on the condition's seed, worker part of nparts;
%   results/err/e2_<set>_<arm>_<seed>.mat (A: arm subset, default all). Stack as E1 (E1_RUN). Resumable.
root = add_project_paths();
for d = {'wpr', 'wps', 'wpn', 'wpt', 'wpc2', 'wpc3'}
    addpath(fullfile(root, 'experiments', d{1}));
end
G = e1_ranges();
if nargin < 5
    A = e2_arms();
end
p = params_default();
w = wpr_params(p);
n = wpn_params(p);
c0 = sk8_px4_params(p);
[p, w] = wpn_sk8px4(p, w, c0, 'WORST');
o0 = wpn_e0_std(struct('methods', {{'N2'}}, 'drag_u', NaN), c0, n);   % E0-std, frozen at 87b4e69
M0 = struct('v', 5, 'tilt_max', tan(pi/4), 'W', [20 50], 'T_cal', 40, 'horizon', 300, 'T_extra', 450, ...
    'va_max', 14.7, 'tol', 2, 'grid', 10, 'return_mode', 'none', 'oracles', false, 'reenter_max', 30, ...
    'shadow_only', true);
od = fullfile(root, 'results', 'err');
if ~exist(od, 'dir')
    mkdir(od);
end
for i = part:nparts:numel(D)
    c = D(i);
    for ia = 1:numel(A)
        a = A(ia);
        f = fullfile(od, sprintf('e2_%s_%s_%d.mat', set, a.name, c.seed));
        if exist(f, 'file')
            continue;
        end
        opt = o0;
        opt.drag_u = c.drag_u;
        if ~c.cal
            opt.cal_sweep = 0;
        end
        if c.share > 0
            opt.truth_drag = struct('share', c.share*[1; 1], 'V_ref', G.V_ref);
        end
        opt.dT_truth = c.dT;
        opt.wind_det = struct('speed', c.speed, 'sigma', c.sigma, 'sigma_floor', G.sigma_floor);
        opt.wind_spec = struct('speed', c.speed, 'sigma', c.sigma, 'model', c.model, 'L_scale', c.L_scale, ...
            'n_tau', G.n_tau, 'fs', G.fs, 'seed_offset', G.seed_offset, 'ramp', c.ramp, 'ramp_dw', c.ramp_dw, ...
            'dgust', c.dgust);
        M = M0;
        if ~isempty(a.sweep)
            M.post_sweep = struct('delay', a.delay, 'amp', a.sweep(1), 'rate', a.sweep(2), 'duration', a.duration);
        end
        if ~isempty(a.oracle)
            M.s0_oracle = a.oracle;
        end
        opt.mission = M;
        t0 = tic;
        r = wpn_simulate(p, w, n, c.seed, 'test', opt);
        r.wall = toc(t0);
        r.cond = c;
        r.arm = a;
        save(f, 'r', '-v7');
        fprintf('e2 %s %s seed %d: %.0f s\n', set, a.name, c.seed, r.wall);
    end
end
end
