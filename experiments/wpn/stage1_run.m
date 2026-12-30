function stage1_run(part, nparts, variant, seeds, tag)
%STAGE1_RUN Staged validation, stage 1 flights (analysis/staged/stage1.md; CHECK_STAGE1).
%   STAGE1_RUN(part, nparts): development seeds 92101-92120 (part:nparts:end), GNSS on for the
%   whole 600 s flight (t_loss = 600 s, no outage), MoTUS wind of the three v1 days, current IMU
%   G1 on the consolidated platform (WPN_SK8PX4, drift WORST, heading 1 deg), estimator D2 drawn
%   per seed (main case), N2 with the step 0 fix. Logs E0 state, covariance, truth and GNSS NIS
%   (opt.log_nees) and writes results/stage1_part<part>.mat (p, v, tilt, gyro-bias block)
%   after every seed; resumes.
%   STAGE1_RUN(part, nparts, variant), stage 1a (diagnosis, E0 unchanged), one truth factor
%   removed at a time: 'D0' baseline (= stage 1), 'D1' no accelerometer / gyro scale and
%   cross-axis errors, 'D2' wind = 10 s centred moving mean of the same MoTUS segment, 'D3'
%   estimator drag exact (D2 = truth, k_d = 1), 'D4' D1 + D2 + D3. Writes
%   results/stage1a_<variant>_part<part>.mat.
%   STAGE1_RUN(part, nparts, variant, seeds, tag), stage 1b: variant 'F' = baseline truth with
%   the stage 1b E0 (opt.e0_aug = SK8_PX4_PARAMS c.e0x); 'F_D4' = truth D4 with that E0;
%   'F_D5' = 'F_D4' with the wind as a 60 s moving mean; 'F_D6' = 'F_D4' with take-off sweeps
%   at 10 deg/s. seeds: the seed list; tag: the set name. Writes
%   results/stage1b_<variant>_<tag>_part<part>.mat.
%   Stage 1c: variant 'C0' = the stage 1 E0; 'C1' = C0 + F2 only (stage 1b E0 with the F1
%   std set to 0: its states inert); 'C2' = C0 + F1 only (F2 prior std set to 0). Baseline
%   truth. Writes results/stage1c_<variant>_<tag>_part<part>.mat.
root = add_project_paths();
for d = {'wpr', 'wps', 'wpn', 'wpt', 'wpc2', 'wpc3'}
    addpath(fullfile(root, 'experiments', d{1}));
end
p = params_default();
w = wpr_params(p);
n = wpn_params(p);
[p, w] = wpn_sk8px4(p, w, sk8_px4_params(p), 'WORST');
T = 600;                            % s, GNSS-phase length (longest v2 t_loss)
n.t_loss_range = [T T];
n.outage = 0;
n.log_tau = 0;
opt = struct('methods', {{'N2'}}, 'cal_sweep', n.esc.cal_sweep, 'e0_consider', n.esc.e0_consider, ...
    'drag_u', NaN, 'log_nees', true);
if nargin < 3
    variant = '';
end
if strncmp(variant, 'F', 1) || any(strcmp(variant, {'C1', 'C2'}))
    c = sk8_px4_params(params_default());
    opt.e0_aug = c.e0x;              % stage 1b E0
    if strcmp(variant, 'C1')
        opt.e0_aug.ea_sigma = [0; 0];        % F2 only
    elseif strcmp(variant, 'C2')
        opt.e0_aug.sa_sigma = zeros(4, 1);   % F1 only
        opt.e0_aug.sg_sigma = zeros(4, 1);
    end
end
if any(strcmp(variant, {'D1', 'D4', 'F_D4', 'F_D5', 'F_D6'}))
    opt.truth_no_scale = true;
end
if any(strcmp(variant, {'D2', 'D4', 'F_D4', 'F_D6'}))
    opt.truth_wind_movmean = 10;     % s
end
if strcmp(variant, 'F_D5')
    opt.truth_wind_movmean = 60;     % s, slow wind only
end
if any(strcmp(variant, {'D3', 'D4', 'F_D4', 'F_D5', 'F_D6'}))
    opt.drag_u = 0;                  % estimator D2 = truth, k_d = 1
end
if strcmp(variant, 'F_D6')
    opt.cal_sweep_rate = 10*pi/180;  % rad/s, slower take-off sweeps
end
mf = fullfile(root, 'results', 'wpn_motus');
opt.wind_data = wpn_wind_data(cellfun(@(dd) fullfile(mf, ['motus_' dd '_anem7.csv']), n.esc2.v1_days, 'UniformOutput', false));
if nargin < 4
    seeds = 92101:92120;
end
seeds = seeds(part:nparts:end);
idx = [1:6, 10:12];                 % p, v, tilt, gyro bias (WPR_INDEX)
f = fullfile(root, 'results', sprintf('stage1_part%d.mat', part));
if strncmp(variant, 'F', 1)
    f = fullfile(root, 'results', sprintf('stage1b_%s_%s_part%d.mat', variant, tag, part));
elseif strncmp(variant, 'C', 1)
    f = fullfile(root, 'results', sprintf('stage1c_%s_%s_part%d.mat', variant, tag, part));
elseif ~isempty(variant)
    f = fullfile(root, 'results', sprintf('stage1a_%s_part%d.mat', variant, part));
end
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
    e = o.nees;
    r = struct('seed', sd, 't', e.t, 'x', e.x(idx, :), 'P', e.P(idx, idx, :), ...
        'xt', [e.xt(1:6, :); e.bg_true], 't_nis', e.t_nis, 'nis', e.nis, ...
        'wind_source', o.params.wind_source, 'wall', toc(t0));
    if isempty(runs)
        runs = r;
    else
        runs(end + 1) = r; %#ok<AGROW>
    end
    save(f, 'runs', '-v7');
    fprintf('stage1%s seed %d: %.0f s\n', variant, sd, r.wall);
end
end
