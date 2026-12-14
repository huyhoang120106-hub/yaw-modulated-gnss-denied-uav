function stage3_run(part, nparts, mode)
%STAGE3_RUN Staged validation, stage 3 flights (analysis/staged/stage3.md; CHECK_STAGE3).
%   STAGE3_RUN(part, nparts, mode): development seeds 92101-92150 (part:nparts:end), the v2 design
%   (t_loss ~ U[120, 600] s as stage 2, GNSS off for the 120 s outage), mode 'dryden' (the WP-N
%   Dryden test wind: 7 m/s toward 30 deg, sigma_u 1.5 m/s, 20 m) or 'motus' (MoTUS wind of the
%   three v1 days; the flights of stage 2), G1 on the consolidated platform (drift WORST, heading
%   1 deg), E0-std (WPN_E0_STD, frozen at 87b4e69), estimator D2 drawn per seed, method N2, with
%   the truth ablations at t_loss (opt.loss_ablate: wind, tilt + accelerometer bias, velocity) and
%   the t_loss snapshot. Writes results/stage3_<mode>_part<part>.mat after every seed; resumes.
root = add_project_paths();
for d = {'wpr', 'wps', 'wpn', 'wpt', 'wpc2', 'wpc3'}
    addpath(fullfile(root, 'experiments', d{1}));
end
p = params_default();
w = wpr_params(p);
n = wpn_params(p);
c = sk8_px4_params(p);
[p, w] = wpn_sk8px4(p, w, c, 'WORST');
opt = wpn_e0_std(struct('methods', {{'N2'}}, 'drag_u', NaN, 'log_loss', true, ...
    'loss_ablate', {{'wind', 'tilt_ba', 'vel'}}), c, n);
if strcmp(mode, 'motus')
    mf = fullfile(root, 'results', 'wpn_motus');
    opt.wind_data = wpn_wind_data(cellfun(@(dd) fullfile(mf, ['motus_' dd '_anem7.csv']), n.esc2.v1_days, 'UniformOutput', false));
end
seeds = 92101:92150;
seeds = seeds(part:nparts:end);
f = fullfile(root, 'results', sprintf('stage3_%s_part%d.mat', mode, part));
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
    ws = struct();
    if isfield(o.params, 'wind_source')
        ws = o.params.wind_source;
    end
    r = struct('seed', sd, 't_loss', o.t_loss, 'res', o.res.N2, 'abl', o.res_abl, 'at_loss', o.at_loss, ...
        'wind_source', ws, 'wall', toc(t0));
    if isempty(runs)
        runs = r;
    else
        runs(end + 1) = r; %#ok<AGROW>
    end
    save(f, 'runs', '-v7');
    fprintf('stage3 %s seed %d: t_loss %.1f s, %.0f s\n', mode, sd, o.t_loss, r.wall);
end
end
