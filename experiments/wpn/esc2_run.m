function esc2_run(set, grade, dcase, part, nparts, variant)
%ESC2_RUN Escape-time v2 runs (analysis/criterion_escape_v2.md): N2 with the step 0 fix.
%   ESC2_RUN(set, grade, dcase, part, nparts), set 'test' (n.esc2.seeds_test on the 11
%   test days) or 'cal' (n.esc2.seeds_cal on all 14 measured days); grade 'G1', 'I' or
%   'T' (WPN_LEVEL); dcase 'main', 'Dm' or 'Dp'; seeds(part:nparts:end).
%   ESC2_RUN(..., 'nosweep'): check (C), without the take-off sweeps (k_d still held).
%   Sensitivity variants (criterion v2 amendment 2; main calibration reused): 'drift_lower'
%   (no gyro temperature drift), 'head_q' (heading noise 0.115 deg), 'head_3' (3 deg).
%   Platform (criterion v2 amendment 1): SK8 with the Pixhawk 4 sensor values
%   (SK8_PX4_PARAMS, WPN_SK8PX4); the grade then swaps the IMU only.
%   Writes results/esc2_<set>_<grade>_<dcase>[_nosweep]_part<part>.mat (runs: WPN_SIMULATE
%   outputs; params.wind_source names the day) after every seed; resumes.
if nargin < 6
    variant = '';
end
root = add_project_paths();
for d = {'wpr', 'wps', 'wpn', 'wpt', 'wpc2', 'wpc3'}
    addpath(fullfile(root, 'experiments', d{1}));
end
p = params_default();
w = wpr_params(p);
n = wpn_params(p);
c = sk8_px4_params(p);
drift = 'WORST';
switch variant
    case 'drift_lower'
        drift = 'LOWER';
    case 'head_q'
        c.mag.heading_noise = c.mag.heading_set(1);
    case 'head_3'
        c.mag.heading_noise = c.mag.heading_set(3);
end
[p, w] = wpn_sk8px4(p, w, c, drift);
[p, w] = wpn_level(p, w, n, grade);
opt = struct('methods', {{'N2'}}, 'cal_sweep', n.esc.cal_sweep, 'e0_consider', n.esc.e0_consider, ...
    'drag_u', n.drag_u(strcmp(n.drag_cases, dcase)));
if strcmp(variant, 'nosweep')
    opt.cal_sweep = 0;
end
if strcmp(set, 'test')
    seeds = n.esc2.seeds_test;
    days = n.esc2.test_days;
else
    seeds = n.esc2.seeds_cal;
    days = [n.esc2.test_days, n.esc2.v1_days];
end
mf = fullfile(root, 'results', 'wpn_motus');
opt.wind_data = wpn_wind_data(cellfun(@(dd) fullfile(mf, ['motus_' dd '_anem7.csv']), days, 'UniformOutput', false));
seeds = seeds(part:nparts:end);
tag = sprintf('esc2_%s_%s_%s', set, grade, dcase);
if ~isempty(variant)
    tag = [tag '_' variant];
end
f = fullfile(root, 'results', sprintf('%s_part%d.mat', tag, part));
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
    out.set = set;
    out.grade = grade;
    out.drag_case = dcase;
    out.variant = variant;
    out.wall = toc(t0);
    if isempty(runs)
        runs = out;
    else
        runs(end + 1) = out; %#ok<AGROW>
    end
    save(f, 'runs', '-v7');
    fprintf('%s seed %d: %.0f s\n', tag, sd, out.wall);
end
end
