function e1_run(part, nparts, set, D, pols)
%E1_RUN Stage E1 (analysis/staged/err/E1_criteria.md) flights: every condition of D (E1_DESIGN)
%   under the three policies of E1_RANGES (fixed, sA, sB) on the condition's seed, worker part of
%   nparts; results/err/e1_<set>_<policy>_<seed>.mat. Stack as R0 (ERR_RUN): S0 branch, v = 5
%   m/s, W [20 50], horizon 300 s, E0-std in the loop, consolidated SK8 + Pixhawk 4. Resumable.
%   pols (optional, stage E1b): subset of the policy names (E1_RANGES sweep table). c.estimator
%   = 'kd' (optional, stage E3): E0-kd (WPN_E0_KD) instead of E0-std.
root = add_project_paths();
for d = {'wpr', 'wps', 'wpn', 'wpt', 'wpc2', 'wpc3'}
    addpath(fullfile(root, 'experiments', d{1}));
end
G = e1_ranges();
if nargin < 5
    pols = G.policies;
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
    for ip = 1:numel(pols)
        pol = pols{ip};
        f = fullfile(od, sprintf('e1_%s_%s_%d.mat', set, pol, c.seed));
        if exist(f, 'file')
            continue;
        end
        opt = o0;
        if isfield(c, 'estimator') && strcmp(c.estimator, 'kd')
            opt = wpn_e0_kd(opt);      % stage E3: E0-kd
        end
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
        if ~strcmp(pol, 'fixed')
            sw = G.sweep.(pol);
            M.post_sweep = struct('delay', 0, 'amp', sw(1), 'rate', sw(2));
        end
        opt.mission = M;
        t0 = tic;
        r = wpn_simulate(p, w, n, c.seed, 'test', opt);
        r.wall = toc(t0);
        r.cond = c;
        r.policy = pol;
        save(f, 'r', '-v7');
        fprintf('e1 %s %s seed %d: %.0f s\n', set, pol, c.seed, r.wall);
    end
end
end
