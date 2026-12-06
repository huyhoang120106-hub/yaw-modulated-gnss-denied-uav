function stage4_run(part, nparts, drift)
%STAGE4_RUN Staged validation, stage 4 flights (analysis/staged/stage4.md; CHECK_STAGE4).
%   STAGE4_RUN(part, nparts, drift): development seeds 92101-92110 (part:nparts:end), the v2
%   design (t_loss ~ U[120, 600] s, GNSS off for 120 s), MoTUS wind of the three v1 days, G1 on
%   the consolidated platform with gyro drift level drift ('WORST' or 'LOWER'), heading 1 deg,
%   E0-std (WPN_E0_STD, frozen at 87b4e69), estimator D2 drawn per seed, method N2. With 'WORST'
%   these are the stage 2 / 3 MoTUS flights of the same seeds. Writes
%   results/stage4_<drift>_part<part>.mat after every seed; resumes.
root = add_project_paths();
for d = {'wpr', 'wps', 'wpn', 'wpt', 'wpc2', 'wpc3'}
    addpath(fullfile(root, 'experiments', d{1}));
end
p = params_default();
w = wpr_params(p);
n = wpn_params(p);
c = sk8_px4_params(p);
[p, w] = wpn_sk8px4(p, w, c, drift);
opt = wpn_e0_std(struct('methods', {{'N2'}}, 'drag_u', NaN), c, n);
mf = fullfile(root, 'results', 'wpn_motus');
opt.wind_data = wpn_wind_data(cellfun(@(dd) fullfile(mf, ['motus_' dd '_anem7.csv']), n.esc2.v1_days, 'UniformOutput', false));
seeds = 92101:92110;
seeds = seeds(part:nparts:end);
f = fullfile(root, 'results', sprintf('stage4_%s_part%d.mat', drift, part));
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
    o = wpn_simulate(p, w, n, sd, 'test', opt);
    r = struct('seed', sd, 't_loss', o.t_loss, 'res', o.res.N2, 'wind_source', o.params.wind_source, 'wall', toc(t0));
    if isempty(runs)
        runs = r;
    else
        runs(end + 1) = r; %#ok<AGROW>
    end
    save(f, 'runs', '-v7');
    fprintf('stage4 %s seed %d: t_loss %.1f s, %.0f s\n', drift, sd, o.t_loss, r.wall);
end
end
