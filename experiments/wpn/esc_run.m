function esc_run(set, grade, dcase, part, nparts)
%ESC_RUN Escape-time runs (analysis/criterion_escape.md): method N2 with the step 0 E0 fix.
%   ESC_RUN(set, grade, dcase, part, nparts): set 'test' (MoTUS wind, n.seeds_test) or
%   'cal' (Dryden test wind, n.esc.seeds_cal); grade 'G1', 'G0' or 'T' (WPN_LEVEL); dcase
%   'main', 'Dm' or 'Dp'; seeds(part:nparts:end). Writes
%   results/esc_<set>_<grade>_<dcase>_part<part>.mat (runs: WPN_SIMULATE outputs with
%   the 1 Hz position covariance Ppp after t_loss) after every seed; resumes.
root = add_project_paths();
for d = {'wpr', 'wps', 'wpn', 'wpt', 'wpc2', 'wpc3'}
    addpath(fullfile(root, 'experiments', d{1}));
end
p = params_default();
w = wpr_params(p);
n = wpn_params(p);
[p, w] = wpn_level(p, w, n, grade);
opt = struct('methods', {{'N2'}}, 'cal_sweep', n.esc.cal_sweep, 'e0_consider', n.esc.e0_consider, ...
    'drag_u', n.drag_u(strcmp(n.drag_cases, dcase)));
if strcmp(set, 'test')
    seeds = n.seeds_test;
    mf = fullfile(root, 'results', 'wpn_motus');
    opt.wind_data = wpn_wind_data({fullfile(mf, 'motus_2018-12-20_anem7.csv'), ...
        fullfile(mf, 'motus_2018-11-15_anem7.csv'), fullfile(mf, 'motus_2018-11-25_anem7.csv')});
else
    seeds = n.esc.seeds_cal;
end
seeds = seeds(part:nparts:end);
f = fullfile(root, 'results', sprintf('esc_%s_%s_%s_part%d.mat', set, grade, dcase, part));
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
    out.wall = toc(t0);
    if isempty(runs)
        runs = out;
    else
        runs(end + 1) = out; %#ok<AGROW>
    end
    save(f, 'runs', '-v7');
    fprintf('%s %s %s seed %d: %.0f s\n', set, grade, dcase, sd, out.wall);
end
end
