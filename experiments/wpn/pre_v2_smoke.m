function pre_v2_smoke(drift, part, nparts, variant)
%PRE_V2_SMOKE Pre-v2 smoke test (analysis/pre_v2_check.md): no v2 test seed or test day used.
%   PRE_V2_SMOKE(drift, part, nparts): development seeds 92101-92110 (WP-N / v1 test seeds),
%   MoTUS wind of the three v1 days (2018-12-20, 11-15, 11-25; calibration-only days in
%   v2), current IMU G1 on the consolidated platform (WPN_SK8PX4, heading 1 deg), gyro
%   drift level 'WORST' or 'LOWER', N2 with the step 0 fix, drag drawn per seed (main
%   case). Writes results/pre_v2_smoke_<drift>_part<part>.mat after every seed; resumes.
%   PRE_V2_SMOKE(..., variant): one-factor ablation of the consolidation (drift WORST):
%   'head05' heading noise 0.5 deg (PLAN.md), 'gnss_plan' PLAN.md GNSS, 'qbg_old' E0 gyro-bias
%   random walk of v1 (Allan proxy), 'v1' the v1 setup (params_default / WPR_PARAMS, L_u fixed).
%   Files results/pre_v2_smoke_<drift>_<variant>_part<part>.mat.
root = add_project_paths();
for d = {'wpr', 'wps', 'wpn', 'wpt', 'wpc2', 'wpc3'}
    addpath(fullfile(root, 'experiments', d{1}));
end
p = params_default();
w = wpr_params(p);
n = wpn_params(p);
if nargin < 4
    variant = '';
end
p0 = p;
w0 = w;
c = sk8_px4_params(p);
if strcmp(variant, 'head05')
    c.mag.heading_noise = p0.mag.heading_noise;
end
if ~strcmp(variant, 'v1')
    [p, w] = wpn_sk8px4(p, w, c, drift);
end
if strcmp(variant, 'gnss_plan')
    p.gnss = p0.gnss;
elseif strcmp(variant, 'qbg_old')
    w.est.q_bg = w0.est.q_bg;
end
opt = struct('methods', {{'N2'}}, 'cal_sweep', n.esc.cal_sweep, 'e0_consider', n.esc.e0_consider, 'drag_u', NaN);
mf = fullfile(root, 'results', 'wpn_motus');
opt.wind_data = wpn_wind_data(cellfun(@(dd) fullfile(mf, ['motus_' dd '_anem7.csv']), ...
    {'2018-12-20', '2018-11-15', '2018-11-25'}, 'UniformOutput', false));
seeds = n.seeds_test(1:10);
seeds = seeds(part:nparts:end);
tag = drift;
if ~isempty(variant)
    tag = [drift '_' variant];
end
f = fullfile(root, 'results', sprintf('pre_v2_smoke_%s_part%d.mat', tag, part));
runs = struct([]);
if exist(f, 'file')
    S = load(f);
    runs = S.runs;
end
for sd = seeds(:).'
    if ~isempty(runs) && any([runs.seed] == sd)
        continue;
    end
    t0 = tic;
    out = wpn_simulate(p, w, n, sd, 'test', opt);
    out.drift = drift;
    out.wall = toc(t0);
    if isempty(runs)
        runs = out;
    else
        runs(end + 1) = out; %#ok<AGROW>
    end
    save(f, 'runs', '-v7');
    fprintf('smoke %s seed %d: %.0f s\n', tag, sd, out.wall);
end
end
