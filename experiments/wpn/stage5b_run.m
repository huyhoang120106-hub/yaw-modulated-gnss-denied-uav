function stage5b_run(part, nparts, scen)
%STAGE5B_RUN Stage 5b flights, pre-entry recalibration (analysis/staged/criterion_c.md).
%   STAGE5B_RUN(part, nparts, scen): development seeds 92101-92150 (part:nparts:end), v2 t_loss
%   design, MoTUS v1 days, G1 (drift WORST, heading 1 deg), main drag case, E0-std (frozen at
%   87b4e69) with its take-off sweeps, method N2, t_loss snapshot. scen:
%     'S0'     no sweep before the loss; oracle branches at t_loss: wind, tilt_ba, all
%     'S1_20', 'S1_40'  alternating +/-180 deg sweeps at 30 deg/s in [t_loss - T_cal, t_loss]
%   Writes results/stage5b_<scen>_part<part>.mat after every seed; resumes.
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
if strcmp(scen, 'S0')
    opt.loss_ablate = {'wind', 'tilt_ba', 'all'};
else
    opt.pre_sweep = str2double(scen(4:end));
end
mf = fullfile(root, 'results', 'wpn_motus');
opt.wind_data = wpn_wind_data(cellfun(@(dd) fullfile(mf, ['motus_' dd '_anem7.csv']), n.esc2.v1_days, 'UniformOutput', false));
seeds = 92101:92150;
seeds = seeds(part:nparts:end);
f = fullfile(root, 'results', sprintf('stage5b_%s_part%d.mat', scen, part));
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
    abl = struct();
    if isfield(o, 'res_abl')
        for nm = fieldnames(o.res_abl).'
            abl.(nm{1}) = struct('x_true', o.res_abl.(nm{1}).x_true, 'x_hat', o.res_abl.(nm{1}).x_hat);
        end
    end
    r = struct('seed', sd, 't_loss', o.t_loss, 'x_true', o.res.N2.x_true, 'x_hat', o.res.N2.x_hat, 'abl', abl, ...
        'at_loss', o.at_loss, 'day', o.params.wind_source.file(end - 19:end - 10), 'wall', toc(t0));
    if isempty(runs)
        runs = r;
    else
        runs(end + 1) = r; %#ok<AGROW>
    end
    save(f, 'runs', '-v7');
    fprintf('stage5b %s seed %d: %.0f s\n', scen, sd, r.wall);
end
end
