function stage2_run(part, nparts)
%STAGE2_RUN Staged validation, stage 2 flights (analysis/staged/stage2.md; CHECK_STAGE2).
%   STAGE2_RUN(part, nparts): development seeds 92101-92150 (part:nparts:end), the v2 design
%   (t_loss ~ U[120, 600] s, 120 s outage, same draws), MoTUS wind of the three v1 days, current
%   IMU G1 on the consolidated platform (drift WORST, heading 1 deg), E0-std (WPN_E0_STD: frozen
%   at 87b4e69), estimator D2 drawn per seed (main case), method N2. Logs the state at t_loss
%   (opt.log_loss) and writes results/stage2_part<part>.mat after every seed; resumes.
root = add_project_paths();
for d = {'wpr', 'wps', 'wpn', 'wpt', 'wpc2', 'wpc3'}
    addpath(fullfile(root, 'experiments', d{1}));
end
p = params_default();
w = wpr_params(p);
n = wpn_params(p);
c = sk8_px4_params(p);
[p, w] = wpn_sk8px4(p, w, c, 'WORST');
opt = wpn_e0_std(struct('methods', {{'N2'}}, 'drag_u', NaN, 'log_loss', true), c, n);
mf = fullfile(root, 'results', 'wpn_motus');
opt.wind_data = wpn_wind_data(cellfun(@(dd) fullfile(mf, ['motus_' dd '_anem7.csv']), n.esc2.v1_days, 'UniformOutput', false));
seeds = 92101:92150;
seeds = seeds(part:nparts:end);
f = fullfile(root, 'results', sprintf('stage2_part%d.mat', part));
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
    r = struct('seed', sd, 't_loss', o.t_loss, 'at_loss', o.at_loss, 'wind_source', o.params.wind_source, 'wall', toc(t0));
    if isempty(runs)
        runs = r;
    else
        runs(end + 1) = r; %#ok<AGROW>
    end
    save(f, 'runs', '-v7');
    fprintf('stage2 seed %d: t_loss %.1f s, %.0f s\n', sd, o.t_loss, r.wall);
end
end
