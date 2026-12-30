function stage5_run(part, nparts, cfg, seeds)
%STAGE5_RUN Staged validation, stage 5 dev flights (analysis/staged/stage5.md; CHECK_STAGE5).
%   STAGE5_RUN(part, nparts, cfg, seeds): development seeds (part:nparts:end of seeds, within
%   92101-92150), the v2 design (t_loss ~ U[120, 600] s, GNSS off for 120 s), MoTUS wind of the
%   three v1 days, G1 on the consolidated platform, E0-std (WPN_E0_STD, frozen at 87b4e69) in the
%   loop with a shadow FEJ copy (M0c), method N2. cfg:
%     'main'   drift WORST, heading 1 deg, dT 2 degC / 120 s, estimator D2 drawn per seed
%     'Dm', 'Dp'  as main with estimator D2 = truth x (1 -/+ 0.15)
%     'lower'  drift LOWER (no gyro drift)
%     'head_q', 'head_3'  heading noise 0.115 / 3 deg (truth and E0's R, amendment 2)
%     'dT1', 'dT4'  truth drift rate 1 / 4 degC per 120 s (gyro Gauss-Markov and accelerometer
%              thermal ramp); E0's gyro-bias random walk stays the dT = 2 value (E0 frozen)
%     'nosweep'  as main without the take-off sweeps (check (C))
%   Writes results/stage5_<cfg>_part<part>.mat after every seed; resumes.
root = add_project_paths();
for d = {'wpr', 'wps', 'wpn', 'wpt', 'wpc2', 'wpc3'}
    addpath(fullfile(root, 'experiments', d{1}));
end
p = params_default();
w = wpr_params(p);
n = wpn_params(p);
c0 = sk8_px4_params(p);
c = c0;
drift = 'WORST';
switch cfg
    case 'lower'
        drift = 'LOWER';
    case 'head_q'
        c.mag.heading_noise = c.mag.heading_set(1);
    case 'head_3'
        c.mag.heading_noise = c.mag.heading_set(3);
    case {'dT1', 'dT4'}
        p1 = p;
        p1.imu.temp.dT = str2double(cfg(3));
        c = sk8_px4_params(p1);
end
[p, w] = wpn_sk8px4(p, w, c, drift);
w.est.q_bg = c0.imu.q_bg;           % E0-std frozen (dT variants change the truth only)
opt = wpn_e0_std(struct('methods', {{'N2'}}, 'drag_u', NaN, 'shadow_fej', true), c0, n);
switch cfg
    case 'Dm'
        opt.drag_u = -1;
    case 'Dp'
        opt.drag_u = 1;
    case 'nosweep'
        opt.cal_sweep = 0;
end
mf = fullfile(root, 'results', 'wpn_motus');
opt.wind_data = wpn_wind_data(cellfun(@(dd) fullfile(mf, ['motus_' dd '_anem7.csv']), n.esc2.v1_days, 'UniformOutput', false));
seeds = seeds(part:nparts:end);
f = fullfile(root, 'results', sprintf('stage5_%s_part%d.mat', cfg, part));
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
    x = o.res.N2;
    r = struct('seed', sd, 't_loss', o.t_loss, 'x_true', x.x_true, 'x_hat', x.x_hat, 'Ppp', x.Ppp, ...
        'x_hat_s', x.x_hat_s, 'Ppp_s', x.Ppp_s, 'diverged', x.diverged, ...
        'day', o.params.wind_source.file(end - 19:end - 10), 'wall', toc(t0));
    if isempty(runs)
        runs = r;
    else
        runs(end + 1) = r; %#ok<AGROW>
    end
    save(f, 'runs', '-v7');
    fprintf('stage5 %s seed %d: %.0f s\n', cfg, sd, r.wall);
end
end
