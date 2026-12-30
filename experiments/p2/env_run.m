function env_run(part, nparts, set, conds, seeds, bank, e_stop, train_log, kdvar)
%ENV_RUN Stage ENV (analysis/PLAN_ENV.md) flights: straight path after a total GNSS loss, the
%   estimator bank on the same sensor stream, truth-state controller (open-loop evaluation).
%   conds: struct array with fields
%     wind   'light' (MoTUS, cal/dev days) | 'moderate' | 'strong' (WFIP2 cal/dev records, Dryden)
%            | 'calm' | 'steady2' | 'steady5' | 'dry02' | 'dry05' | 'dry10' | 'vk05' (synthetic,
%            GUST_SERIES2: mean m/s, Dryden / von Karman sigma_u)
%     speed  [m/s] commanded path speed
%     model  'base' | 'dp15' | 'dm15' | 'dp30' | 'dm30' (estimator D2 = truth x (1 +/- 0.15 / 0.30))
%            | 'sh08' (truth linear-drag share 0.8 at 10 m/s, B2a) | 'vib1' / 'vib2' (raw motor vibration, n.vib
%            entry 2 / 3: 15 / 30 m/s^2) | 'vp015' / 'vp085' / 'vp280' (post-filter vibration from real
%            PX4 logs, B2a: 0.15 / 0.85 / 2.8 m/s^2; stage TI-2V) | 'nocal' (no take-off
%            calibration) | 'dT5' (5 degC thermal ramp after the loss) | 'lintruth' (truth = CB
%            linear fit; check K3 only)
%     gv     (optional) true: stage G1, GNSS velocity logged (WPN_SIMULATE opt.gnss_vel)
%     ret    (optional) stage RT: struct(grid [s], W [m], slack [s]): out-and-back trials of the flying filter,
%            the turn at each grid time after the loss, per W, stopped at the first failure (r.mis.S0.trials)
%     yaw    'Y0' held | 'Y1' one 90 deg turn after detection | 'Y2' one +/-180 deg period
%            | 'Y012' all three as branches of one flight at t_loss (r.mis.yaw names r.mis.S0)
%   bank (optional) cell list of ENV_MEMBER names, default {std, ins, hold, kd, cons15, lin}; 'e1g' (stage
%   E1a, the new estimator) needs cond field gv (GNSS velocity) and takes its settings from E1G_PARAMS;
%   e_stop (optional) [m]: a member beyond it is no longer flown; the branch ends when all are.
%   train_log (optional) [s]: stage ENV0b GNSS-phase training samples (r.mis.S0(1).env.tr); bank {}
%   flies E0 only. Member 'kdnn' loads results/env/nn_<law>.mat, law 'sh08' for model 'sh08', else
%   'base' (ENV0b: networks trained on the dev training seeds of that truth law).
%   kdvar (optional): stage ENV1b struct(T_win, bound, nis_tau, nis_ratio) for kdwin / kdbnd / kdnis.
%   Every (cond, seed) of seeds(part:nparts:end) is flown once; all bank members share the flight.
%   Files results/env/<set>_<tag>_<seed>.mat, tag = <wind>_v<speed>_<model>_<yaw>. Resumable.
root = add_project_paths();
for d = {'wpr', 'wps', 'wpn', 'wpt', 'wpc2', 'wpc3', 'p2'}
    addpath(fullfile(root, 'experiments', d{1}));
end
G = e1_ranges();
p = params_default();
w = wpr_params(p);
n = wpn_params(p);
c0 = sk8_px4_params(p);
[p, w] = wpn_sk8px4(p, w, c0, 'WORST');
o0 = wpn_e0_std(struct('methods', {{'N2'}}, 'drag_u', NaN), c0, n);   % E0-std, frozen at 87b4e69
if nargin < 6 || (isnumeric(bank) && isempty(bank))
    bank = {'std', 'ins', 'hold', 'kd', 'cons15', 'lin'};
end
if nargin < 7
    e_stop = [];
end
if nargin < 8
    train_log = [];
end
if nargin < 9
    kdvar = [];                     % stage ENV1b: parameters of kdwin / kdbnd / kdnis (ENV1B_CELLS)
end
M0 = struct('tilt_max', tan(pi/4), 'W', 1e9, 'T_cal', 40, 'horizon', 600, 'T_extra', 750, ...
    'va_max', 14.7, 'tol', 2, 'grid', 10, 'return_mode', 'none', 'oracles', false, 'reenter_max', 30, ...
    'shadow_only', true);   % W 1e9: no violation stop (all estimators logged to the horizon)
syn = struct('calm', [0 0], 'steady2', [2 0], 'steady5', [5 0], 'dry02', [2 0.2], 'dry05', [2 0.5], ...
    'dry10', [2 1.0], 'vk05', [2 0.5], ...   % RANGE: [mean m/s, sigma_u m/s] (PLAN_ENV Section 3)
    'dry13', [13.4 1.6], ... % CHECK: stage DG2 diagnosis only, segment 92754's mean speed and mean axis sd (DG_criteria.md)
    'dry09', [9 1.6]);      % CHECK: stage DG2 revision 1, the strongest mean the synthetic run accepts (va_max 14.7 m/s)
od = fullfile(root, 'results', 'env');
if ~exist(od, 'dir')
    mkdir(od);
end
J = zeros(0, 2);
for ic = 1:numel(conds)
    for is = 1:numel(seeds)
        J(end + 1, :) = [ic, is]; %#ok<AGROW>
    end
end
for j = part:nparts:size(J, 1)
    c = conds(J(j, 1));
    sd = seeds(J(j, 2));
    tag = sprintf('%s_v%d_%s_%s', c.wind, round(c.speed), c.model, c.yaw);
    cl = isfield(c, 'ctrl') && strcmp(c.ctrl, 'est');   % stage ENV-D: the controller flies on the main filter
    if cl
        tag = [tag '_cl' c.main];
    end
    f = fullfile(od, sprintf('%s_%s_%d.mat', set, tag, sd));
    if exist(f, 'file')
        continue;
    end
    opt = o0;
    opt.env = struct('bank', {bank}, 'truth_ctrl', true, 'e_stop', e_stop, 'train_log', train_log, ...
        'kdvar', kdvar);
    if isfield(c, 'bank') && ~isempty(c.bank)
        opt.env.bank = c.bank;      % stage ENV-D: per-cell bank (no member copied from a kdall main filter)
    end
    if isfield(c, 'ram_sd') && ~isempty(c.ram_sd)
        opt.env.ram_sd = c.ram_sd;  % stage RN sweep: the members' drag-measurement model error [m/s^2]
    end
    if isfield(c, 'sd') && ~isempty(c.sd)
        opt.env.sd = c.sd;          % stage B2: the strapdown base for every member
    end
    if any(~cellfun(@isempty, regexp(opt.env.bank, '^(e1g|e1h|e1i|e1j|e1k|e2|e0c|e0p|kdc|kdv|linc|khc|crc|iae|vb)', 'once')))   % E1g and the G3b-G3e competitors
        opt.env.e1 = e1g_params(p, w);   % stage E1a: settings of the E1g bank member
        opt.env.akf = akf_params();      % stage G3e: settings of the IAE / VB-AKF competitors
        if isfield(c, 'akf_mem') && ~isempty(c.akf_mem)
            opt.env.akf = akf_memory(opt.env.akf, c.akf_mem);   % stage RN revision 7: the competitors' memory tuned
        end
        if isfield(c, 'e1over') && ~isempty(c.e1over)
            assert(~strcmp(set, 's3'), 'env_run:e1over', 'diagnosis overrides (e1over) are not allowed in a judged set');
            % diagnosis only (never in a judged cell): fields set on the E1g / E2 settings, e.g. dbg_log, sig_floor_rel
            fo = fieldnames(c.e1over);
            for i = 1:numel(fo)
                opt.env.e1.(fo{i}) = c.e1over.(fo{i});
            end
        end
        if isfield(c, 'e1est') && ~isempty(c.e1est)
            opt.env.e1.est = c.e1est;     % stage G1c: E1g's gust statistic ('lag1')
        end
        if isfield(c, 'e1cal') && ~isempty(c.e1cal)
            opt.env.e1.cal = c.e1cal;     % stage DR: E1g calibrates its drag (E1G_DRAGFIT)
        end
        if isfield(c, 'normal') && ~isempty(c.normal) && c.normal
            opt.env.e1.cal_pre = false;   % stage NM: no calibration and no rehearsal before the loss (normal mission);
            opt.env.e1.reh_post = true;   % the calibration comes after the return (WPN_SIMULATE RELEARN_LEG 'nm')
            opt.env.e1.cal_wind = 'filter';   % the drag fit with the filter's own wind (E1G_DRAGFIT; user 2026-11-24)
        end
    end
    if isfield(c, 'normal') && ~isempty(c.normal) && c.normal
        opt.no_fig8 = true;         % stage NM: no figure-eight before the loss
    end
    if cl
        opt.env.truth_ctrl = false;
        opt.env.main = c.main;      % 'std' (E0-std) | 'kdall' (drag scale estimated over the whole flight)
    end
    if any(strcmp(bank, 'kdnn'))
        law = 'base';
        if strcmp(c.model, 'sh08')
            law = 'sh08';
        end
        Z = load(fullfile(od, ['nn_' law '.mat']));
        opt.env.nn = struct('net', Z.net, 'box', Z.box);
    end
    M = M0;
    M.v = c.speed;
    if isfield(c, 'horizon') && ~isempty(c.horizon)
        M.horizon = c.horizon;      % smoke runs only (shorter branch after the loss)
    end
    if isfield(c, 'T_extra') && ~isempty(c.T_extra)
        M.T_extra = c.T_extra;      % stage NM: a longer mission after the loss (noise draws, WPN_SIMULATE)
    end
    if isfield(c, 'relearn') && ~isempty(c.relearn)
        M.relearn = true;           % stage MR: return at once, re-learn in the GNSS zone, re-enter (WPN_SIMULATE)
        M.relearn_Tmin = c.relearn.Tmin;   % re-learning leg: minimum / maximum time, wind-estimate settling test
        M.relearn_Tmax = c.relearn.Tmax;
        M.relearn_lag = c.relearn.lag;
        M.relearn_tol = c.relearn.tol;
        M.ret_man = c.relearn.man;
        M.cal_man = c.relearn.cal_man;
        M.relearn_back = c.relearn.back;
        if isfield(c.relearn, 'legs') && ~isempty(c.relearn.legs)
            M.relearn_legs = c.relearn.legs;   % stage M8: re-learning legs from the same regain ('cruise', 'f8')
        end
        if isfield(c.relearn, 'Tfwd')
            M.nm_Tfwd = c.relearn.Tfwd;         % stage NM: back leg / forward run-up time, figure-eight loops [min max],
            M.nm_loops = c.relearn.loops;       % calibration window tail after the speed-up
            M.nm_cal_tail = c.relearn.cal_tail;
        end
        if isfield(c.relearn, 'f8_yaw') && c.relearn.f8_yaw
            M.nm_f8_yaw = true;                 % stage YC: heading changes in the calibration figure-eight
        end
        if isfield(c.relearn, 'f8_amp') && ~isempty(c.relearn.f8_amp)
            M.nm_f8_amp = c.relearn.f8_amp;     % stage YC: the calibration figure-eight's half width [m]
        end
        if isfield(c.relearn, 'ret') && ~isempty(c.relearn.ret)
            M.nm_ret = c.relearn.ret;           % stage RQ: out-and-back from the entry, struct(W [m], tol [m])
        end
        if isfield(c.relearn, 'f8_adapt') && ~isempty(c.relearn.f8_adapt)
            M.nm_f8_adapt = c.relearn.f8_adapt; % stage CF method 2: the flyer sizes its loops (F8_ADAPT)
        end
        if isfield(c.relearn, 'cal_all') && c.relearn.cal_all
            M.nm_cal_all = true;                % stage YC: calibrate on all figure-eight loops
        end
        if isfield(c.relearn, 'until_regain')
            M.ret_until_regain = c.relearn.until_regain;   % stage NM: back on until GNSS returns (at most ret_max s),
            M.ret_max = c.relearn.ret_max;                 % re-anchored ret_settle s after the regain
            M.ret_settle = c.relearn.ret_settle;
        end
        if isfield(c.relearn, 'test_edge_shift')
            M.test_edge_shift = c.relearn.test_edge_shift;   % TEST ONLY (NM fallback test): the true edge moved back
        end
    end
    if isfield(c, 'ret') && ~isempty(c.ret)
        M.return_mode = 'tgrid';    % stage RT: out-and-back trials of the flying filter (WPN_SIMULATE)
        M.ret_grid = c.ret.grid;
        M.ret_W = c.ret.W;
        M.ret_slack = c.ret.slack;
        if isfield(c.ret, 'yaw')
            M.ret_yaw = c.ret.yaw;  % stage YR: return manoeuvres (0 nose held, 1 nose turned by 180 deg)
        end
    end
    model = c.model;
    if strcmp(c.wind, 'seg')
        % PLAN_v5 S3: the seed's measured wind segment and its vibration group (S3_SEGMENTS table, c.seg_table)
        sr = c.seg_table([c.seg_table.seed] == sd);
        assert(numel(sr) == 1, 'env_run:seg', 'seed %d has no segment in the table', sd);
        Bk = load(fullfile(root, c.seg_bank));
        opt.wind_seg = struct('w', double(squeeze(Bk.segs_cms(sr.row, 1:2, :)))/100, 'fs', double(Bk.fs), ...
            'file', c.seg_bank, 'seg', sr.row);
        if isfield(c, 'novib') && ~isempty(c.novib) && c.novib
            % stage DG2 (DG_criteria.md; diagnosis only, never in a judged set): the segment's wind without its vibration
            assert(~any(strcmp(set, {'s3', 'rn', 'rnw', 'rnt05', 'rnt2', 'rnq', 'rnqw'})) && ~strncmp(set, 'r4', 2), 'env_run:novib', ...
                'novib is a diagnosis switch');
        else
            model = [model '+' sr.vib];
        end
    end
    for mpart = regexp(model, '\+', 'split')   % stage G1c: '+' combines models (e.g. 'sh08+vp085')
        mp = mpart{1};
        switch mp
            case 'base'
            case {'dp15', 'dm15', 'dp30', 'dm30'}
                opt.drag_u = sign((mp(2) == 'p') - 0.5)*str2double(mp(3:4))/15;   % +/-1, +/-2
            case 'sh08'
                opt.truth_drag = struct('share', [0.8; 0.8], 'V_ref', G.V_ref);
            case 'tdb2a'
                % stage DR: per-seed truth drag law, linear share at V_ref drawn per axis
                opt.truth_drag_draw = struct('range', [0.68 0.98], 'V_ref', G.V_ref);   % RANGE: B2a D5 IQR of the
                                            % linear share at 10 m/s (x axis; analysis/staged/B2a.md)
            case 'nocal'
                opt.cal_sweep = 0;
            case 'dT5'
                opt.dT_truth = 5;
            case 'lintruth'
                opt.truth_drag = 'linear';
            case 'vib1'
                opt.vib = 2;                % stage TI-2V: motor vibration, first non-zero level of WPN_PARAMS n.vib
                                            % (entry 2, 15 m/s^2); TI-2's 'vib1' flights used entry 1 = off (bug)
            case 'vib2'
                opt.vib = 3;                % stage TI-2V: second non-zero level (entry 3, 30 m/s^2, peak limit)
            case {'vrlo', 'vrmid', 'vrhi', 'vrall'}
                % stage V1: real coloured vibration (data/vib_real.csv, RV2 healthy vehicles), the vehicle drawn
                % per seed within the group of its per-sample sigma (README_vib.md)
                [lib, sg] = vib_lib(root);
                lim = [0.6 1.3];            % [m/s^2] CHECK: group bounds of the per-sample sigma (low < 0.6 <= mid < 1.3 <= high)
                switch mp
                    case 'vrlo'
                        gr = find(sg < lim(1));
                    case 'vrmid'
                        gr = find(sg >= lim(1) & sg < lim(2));
                    case 'vrhi'
                        gr = find(sg >= lim(2));
                    otherwise
                        gr = 1:numel(sg);
                end
                opt.vib_real = struct('lib', {lib}, 'group', gr);
            case {'vp015', 'vp085', 'vp280', 'vp220'}
                opt.vib = find(strcmp(mp, {'vp015', 'vp085', 'vp280', 'vp220'})) + 3;   % vp220: entry 7 (RV1b)   % stage TI-2V: post-filter
                                            % vibration from real PX4 logs (B2a), n.vib entries 4-6: 0.15 / 0.85 / 2.8 m/s^2
            otherwise
                error('env_run:model', 'unknown model %s', mp);
        end
    end
    Y1 = struct('delay', 0, 'amp', pi/2, 'rate', pi/4, 'duration', Inf, 'mode', 'turn');
    Y2 = struct('delay', 0, 'amp', pi, 'rate', pi/4, 'duration', 4*pi/(pi/4), ...
        'mode', 'alternating');   % one period: 16 s, ends at psi0
    switch c.yaw
        case 'Y0'
        case 'Y1'
            M.post_sweep = Y1;
        case 'Y2'
            M.post_sweep = Y2;
        case 'Y012'
            M.yaw_set = struct('name', {'Y0', 'Y1', 'Y2'}, 'post_sweep', {[], Y1, Y2});
        otherwise
            error('env_run:yaw', 'unknown yaw %s', c.yaw);
    end
    switch c.wind
        case 'seg'                  % PLAN_v5 S3: set above (opt.wind_seg)
        case 'light'
            T = textscan(fileread(fullfile(root, 'data', 'motus_days.csv')), '%s %s %f %f %f %f %f %s', ...
                'Delimiter', ',', 'HeaderLines', 1);
            dd = T{1}(strncmp(T{8}, 'calibration', 11));
            mf = fullfile(root, 'results', 'wpn_motus');
            opt.wind_data = wpn_wind_data(cellfun(@(x) fullfile(mf, ['motus_' x '_anem7.csv']), dd, ...
                'UniformOutput', false));
        case {'moderate', 'strong'}
            T = textscan(fileread(fullfile(root, 'results', 'p2', ['wfip2_cal_' c.wind '.csv'])), '%s %f %f %f', ...
                'Delimiter', ',');
            [days, ~, ix] = unique(T{1});
            rec = cell(numel(days), 1);
            for i = 1:numel(days)
                rec{i} = [T{2}(ix == i), T{3}(ix == i)*pi/180, T{4}(ix == i)];
            end
            opt.wind_stats = struct('days', {days}, 'rec', {rec});
        otherwise
            ms = syn.(c.wind);
            mdl = 'dryden';
            if strncmp(c.wind, 'vk', 2)
                mdl = 'vonkarman';
            end
            if ms(2) == 0
                mdl = 'none';
            end
            opt.wind_det = struct('speed', ms(1), 'sigma', ms(2), 'sigma_floor', G.sigma_floor);
            opt.wind_spec = struct('speed', ms(1), 'sigma', ms(2), 'model', mdl, 'L_scale', 1, ...
                'n_tau', G.n_tau, 'fs', G.fs, 'seed_offset', G.seed_offset, 'ramp', [], 'ramp_dw', [], ...
                'dgust', []);
    end
    if isfield(c, 'gv') && c.gv
        opt.gnss_vel = true;        % stage G1: GNSS velocity (not fused by the EKFs; E1g / E2 use it, E1G_POST)
    end
    opt.mission = M;
    t0 = tic;
    pc = p;
    if isfield(c, 'q_wbar') && ~isempty(c.q_wbar)
        assert(isfield(pc.proto2d.est, 'q_wbar'), 'env_run:q_wbar', 'p.proto2d.est.q_wbar missing');   % read by P2D_EKF_MODEL
        pc.proto2d.est.q_wbar = c.q_wbar;   % stage RN revision 10: the filters' mean-wind random walk for this cell (kept in r.cond)
    end
    r = wpn_simulate(pc, w, n, sd, 'test', opt);
    r.wall = toc(t0);
    r.cond = c;
    r.bank = opt.env.bank;
    r.platform = platform_tag(root);   % MATLAB / Octave version and code commit (one platform per stage)
    save(f, 'r', '-v7');
    fprintf('env %s %s seed %d: %.0f s\n', set, tag, sd, r.wall);
end
end

function [lib, sg] = vib_lib(root)
% Stage V1: the real-vibration library (data/vib_real.csv: vehicle, ax, ay), one 2 x n block per vehicle, and
% each vehicle's per-sample sigma sqrt(mean((a_k - a_k-1)^2) / 2) over the two axes (as RV1). Loaded once.
persistent L S
if isempty(L)
    T = textscan(fileread(fullfile(root, 'data', 'vib_real.csv')), '%f %f %f', 'Delimiter', ',', 'HeaderLines', 1);
    iv = T{1};
    nv = max(iv);
    L = cell(1, nv);
    S = zeros(1, nv);
    for i = 1:nv
        k = iv == i;
        L{i} = [T{2}(k).'; T{3}(k).'];
        S(i) = sqrt(mean(mean(diff(L{i}, 1, 2).^2, 2)/2));
    end
end
lib = L;
sg = S;
end

function t = platform_tag(root)
% Platform and code version of a run: the two platforms draw different random numbers (RAND_STREAM).
t = struct('octave', exist('OCTAVE_VERSION', 'builtin') > 0, 'version', version(), 'commit', '');
[st, out] = system(sprintf('git -C "%s" rev-parse --short HEAD', root));
if st == 0
    t.commit = strtrim(out);
end
end
