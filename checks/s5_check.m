function T = s5_check(tag, od, ref_dir, ref_tag, ex)
%S5_CHECK The data gatherer of the S5 3D pilot / smoke checks (analysis/staged/env/S5_criteria.md Section 5 item 6, Section 6): reads
%   the flight files of a p3n run and writes, next to them, <tag>_flights.csv (one row per EXPECTED (seed, flyer), whether or not
%   the file exists, with every field the checks C1-C5, V, W, D read) and <tag>_features.csv (P3N_EXPORT with dref 'entry'). It
%   judges nothing: every threshold lives in experiments/ml/s5_eval.py (constants marked CHECK), which reads these two CSVs.
%   T = S5_CHECK(tag, od, ref_dir, ref_tag, ex)
%     tag      's5f' (seeds 92651 92701 92751) or 's5g' (RN_PRE_SEEDS), flyers e2cm e0cm iaer iaert vb vbt e0p e0p_def (Section 1);
%              's6' (S6_SEEDS, S6_criteria.md Section 2), the same flyers with iaer100 and iaert100 after iaert (Section 1);
%              'dg2' (DG2_criteria.md Section 12: dg2_seeds, 64 unseen dev segments), the flyers e2cm3 e0cm3 e2cm2 iaer2 iaert2 iaer1002 iaert1002 vb2 vbt2 e0p e0p_def;
%                    the flights table has v3_flag, v3_Tw and the export has wh_n, wh_e after cal_ok (only this tag)
%              's7' (S7 ticket: the 600 seeds of data/s7/s7_segments.csv via S7_SEEDS, set 's7'), the flyers e2cm3 e0cm3 iaer2 iaert2 iaer1002 iaert1002 vb2 vbt2 e0p e0p_def (6000 flights); the same columns as dg2;
%              's8' (S78_criteria.md Section 20: the 600 test seeds via S8_SEEDS, set 's8', refused without data/s8/RELEASED), the 10 flyers of s78_eval.s8_flyers (6000 flights); the v5 columns,
%                    and a second export s8_tol.csv at W 10, 30, 40 for the tolerance curve
%              'v5' (V5_criteria.md Section 7: v5_seeds, the 139 clean dev segments, set 's3'), the flyers e2cm5 e0cm5 e2cm3 e0p_def e0p (695 flights); the same columns as dg2
%                    plus strap_flag (1 for the flyers built with fc.strap: e2cm5, e0cm5) after v3_Tw
%              'c0d' (C0_criteria.md Section 7: the 3D oracle bound on the v5 base; V5_SEEDS, set 's3'), the flyers e2cm5 iaer1005 vb5 e0p_def e2oi5 e2of5 (834 flights); the v5 columns
%                    plus the oracle's read log oracle_* (NaN and oracle_present 0 for a real flyer)
%              'c0e' (C0_criteria.md Section 9), the flyers e2cm5 e2oxoff5 e2oxw25 e2oxw35 (556 flights); the c0d columns
%              'cdrag' (S78_criteria.md Section 20 item 8), as cimu / cmas with e0cm5_pool and e0p_def_cm (973 flights)
%              'crc' (CRC_criteria.md; V5_SEEDS, set 's3'): e2cm5 and the four builds of the rival Crocoll (695 flights); the v5 columns
%              'spd' (SPEED_criteria.md; V5_SEEDS, set 's3'): the 33 flyers of SPD_FLYERS (4587 flights); the v5 columns, a second export spd_corr.csv (leaving the corridor
%                    counts as lost) and spd_plan.csv (SPD_PLAN: the speed flown, the flyer's own plan, the speed over ground and the distance from the line)
%              'cimu', 'cmas' (S78_criteria.md Section 17; V5_SEEDS, set 's3'), the flyers e2cm5 e0cm5 iaer1005 vb5 e0p_def in a sensitivity condition (695 flights each); the v5 columns
%              'fc' (FC_criteria.md; V5_SEEDS, set 's3'), e2cm5 and 12 rivals with a tuned constant wind law / our path / a clean magnetometer (1807 flights); the v5 columns
%              'dg' (S6_SEEDS, DG_dev_criteria.md Section 10), the flyers e2cm2 e0cm2 iaer2 iaert2 iaer1002 iaert1002 vb2 vbt2 e0p e0p_def
%     od       folder of the files <tag>_<flyer>_<seed>.mat (default results/env, the GitHub workflow's)
%     ref_dir, ref_tag   (optional) folder and tag of the 5f files, for the determinism check D (5g on the 5f seeds)
%     ex       (optional, tests) struct with seeds and flyers overriding the expected set of the tag
%   T the flights table as a cell array with its header (also written). Octave and MATLAB. Reads flight files only.
%   Columns (flights.csv): the file (exists, readable, log_finite), the mission outcome (regained, entered, nonentry_class,
%   last_event, out), the run's record (mode, cfg_sim_n, commit, wall), the events and n_loops, the calibration (cal_present, cal_ok,
%   cal_n, dm_err = the worst relative difference between the drag model held at the entry and the calibrated one, NaN unless
%   cal_ok = 1), the E2 law and the filter's settings at the entry (law_*, n_law_id, n_law_app, em_*, em0_*; c3a_err = worst relative
%   difference of em.sig_h, tau_h, q_wbar from the law with the floors of E3G_POST, c3_move = worst relative difference of the same
%   three from their build values, v_err = the same for sig_v, tau_v), the first-loss error e_first, the entry error e_entry,
%   frac_sat, frac_clamp, tilt_max, and det / det_same_commit against ref_dir. The settings an akf3 flyer was built with (S6 check A,
%   env.akf_set at the first loss): akf_N_am, akf_N_b, akf_N_g (window sizes of the settings), akf_rho_am/b/g, akf_n_iter, akf_alpha0, akf_dt,
%   akf_baro_every, akf_gnss_every (the steps the seconds reading used), akf_Nu_am/b/g (the window of the built state; NaN for VB). NaN
%   for the other flyers.
root = add_project_paths();
for d = {'wpr', 'wpn', 'p3d', 'p2'}
    addpath(fullfile(root, 'experiments', d{1}));
end
if nargin < 2 || isempty(od)
    od = fullfile('results', 'env');
end
if nargin < 3
    ref_dir = '';
end
if nargin < 4
    ref_tag = '';
end
flyers = {'e2cm', 'e0cm', 'iaer', 'iaert', 'vb', 'vbt', 'e0p', 'e0p_def'};
switch tag
    case 's5f'
        seeds = [92651 92701 92751];
    case 's5g'
        seeds = rn_pre_seeds();
    case 's6'
        seeds = s6_seeds();
        flyers = {'e2cm', 'e0cm', 'iaer', 'iaert', 'iaer100', 'iaert100', 'vb', 'vbt', 'e0p', 'e0p_def'};
    case 'dg'
        seeds = s6_seeds();
        flyers = {'e2cm2', 'e0cm2', 'iaer2', 'iaert2', 'iaer1002', 'iaert1002', 'vb2', 'vbt2', 'e0p', 'e0p_def'};
    case 'dg2'
        seeds = dg2_seeds();
        flyers = {'e2cm3', 'e0cm3', 'e2cm2', 'iaer2', 'iaert2', 'iaer1002', 'iaert1002', 'vb2', 'vbt2', 'e0p', 'e0p_def'};
    case 'v5'
        seeds = v5_seeds();                          % experiments/p2/v5_seeds.m: every QC- and rule-H-clean dev segment (V5_criteria.md Section 3)
        flyers = {'e2cm5', 'e0cm5', 'e2cm3', 'e0p_def', 'e0p'};
    case 'c0d'
        seeds = v5_seeds();                          % the same 139 dev segments as v5 (C0_criteria.md Section 7)
        flyers = {'e2cm5', 'iaer1005', 'vb5', 'e0p_def', 'e2oi5', 'e2of5'};
    case 'c0e'
        seeds = v5_seeds();                          % C0_criteria.md Section 9: the repaired oracles on the same 139 segments; e2cm5 again as the reference of M5
        flyers = {'e2cm5', 'e2oxoff5', 'e2oxw25', 'e2oxw35'};
    case {'cimu', 'cmas'}
        seeds = v5_seeds();                          % the same 139 dev segments (S78_criteria.md Section 17: sensitivity conditions, cfg.cond 'imu' / 'mass')
        flyers = {'e2cm5', 'e0cm5', 'iaer1005', 'vb5', 'e0p_def'};
    case 'cdrag'
        seeds = v5_seeds();                          % S78_criteria.md Section 20 item 8: linear true drag (cfg.cond 'drag'), the same 139 dev segments
        flyers = {'e2cm5', 'e0cm5', 'e0cm5_pool', 'iaer1005', 'vb5', 'e0p_def', 'e0p_def_cm'};
    case 'fc'
        seeds = v5_seeds();                          % FC_criteria.md: the same 139 dev segments; e2cm5 against rivals with a tuned constant wind law, our path, a clean magnetometer
        flyers = {'e2cm5', 'e0cm5_q05', 'e0cm5_q10', 'e0cm5_med', 'e0cm5_pool', 'iaer1005_q05', 'iaer1005_q10', 'iaer1005_med', 'iaer1005_pool', 'iaer1005_our', ...
            'vb5_q05', 'vb5_pool', 'e0p_def_cm'};
    case 'crc'
        seeds = v5_seeds();                          % CRC_criteria.md: the same 139 dev segments; e2cm5 against the quadrotor vehicle-model rival (Crocoll) on the same base
        flyers = {'e2cm5', 'crc5', 'crc5n', 'crc5n_pool', 'crc5x_pool'};
    case 'spd'
        seeds = v5_seeds();                          % SPEED_criteria.md: the same 139 dev segments; every flyer's final pass at 5, 8, 11, 14 m/s, and e2cm5 at the speed it chooses itself
        flyers = spd_flyers();
    case 's7'
        seeds = s7_seeds();                          % the 600 calibration seeds of data/s7/s7_segments.csv (S7 ticket), read from the file
        flyers = {'e2cm3', 'e0cm3', 'iaer2', 'iaert2', 'iaer1002', 'iaert1002', 'vb2', 'vbt2', 'e0p', 'e0p_def'};
    case 's8'
        seeds = s8_seeds();                          % the 600 test seeds; P3N_SEG_SET refuses without data/s8/RELEASED before any file is read
        flyers = {'e2cm5', 'e0cm5', 'e0cm5_pool', 'iaer1005', 'iaer1005_q10', 'vb5', 'vb5_q05', 'e0p_def_cm', 'e0p_def', 'e0p_def_hd'};
    otherwise
        assert(nargin >= 5 && isfield(ex, 'seeds'), 's5_check:tag', 'tag "%s" has no expected set (s5f | s5g, or pass ex)', tag);
        seeds = ex.seeds;
end
if nargin >= 5 && isstruct(ex)
    if isfield(ex, 'seeds')
        seeds = ex.seeds;
    end
    if isfield(ex, 'flyers')
        flyers = ex.flyers;
    end
end
p = params_default();
c = sk8_px4_params(p);
pw = wpn_sk8px4(p, wpr_params(p), c, 'WORST');
p3 = p3_sk8px4(p3_params(pw), c);
g1 = e1g_params(pw, wpr_params(pw));             % the floors E3G_POST applies to the law (sig_floor, e2_qfloor)
ev_names = {'t_loss', 't_det', 't_regain', 't_back', 't_f8', 't_runup', 't_cal_end', 't_entry'};
hd = [{'tag', 'seed', 'flyer', 'exists', 'readable', 'log_finite', 'regained', 'entered', 'nonentry_class', 'last_event', 'out', ...
    'mode', 'cfg_sim_n', 'commit', 'wall'}, ev_names, {'fallback', 'n_loops', 'pass_cut', 'reenter_cut', 'cal_present', 'cal_ok', 'cal_n', 'dm_err', ...
    'law_present', 'law_sig', 'law_T', 'law_q', 'n_law_id', 'n_law_app', 'em_sig_h', 'em_tau_h', 'em_q_wbar', 'em_sig_v', ...
    'em_tau_v', 'em_q_wz', 'em_P39', 'em0_sig_h', 'em0_tau_h', 'em0_q_wbar', 'em0_sig_v', 'em0_tau_v', 'c3a_err', 'c3_move', ...
    'v_err', 'e_first', 'e_entry', 'frac_sat', 'frac_clamp', 'tilt_max', 'det', 'det_same_commit', 'akf_N_am', 'akf_N_b', 'akf_N_g', ...
    'akf_rho_am', 'akf_rho_b', 'akf_rho_g', 'akf_n_iter', 'akf_alpha0', 'akf_dt', 'akf_baro_every', 'akf_gnss_every', 'akf_Nu_am', ...
    'akf_Nu_b', 'akf_Nu_g', 'vel_fused', 'v_first'}];
is2 = any(strcmp(tag, {'dg2', 's7', 's8', 'v5', 'c0d', 'c0e', 'cimu', 'cmas', 'cdrag', 'fc', 'spd', 'crc'}));   % the dg2 columns (v3_flag, v3_Tw, wh_n, wh_e) for the four
segset = 's3';
if any(strcmp(tag, {'s7', 's8'}))
    segset = tag;
end
if is2
    hd = [hd, {'v3_flag', 'v3_Tw'}];       % DG2_criteria.md Section 12: fc.post.e2_v3 of the flyer's configuration (1 / 0), E2 v3's T_w at the entry
end
if any(strcmp(tag, {'s8', 'v5', 'c0d', 'c0e', 'cimu', 'cmas', 'cdrag', 'fc', 'spd', 'crc'}))
    hd = [hd, {'strap_flag'}];             % V5_criteria.md Section 7: fc.strap of the flyer's configuration (1 / 0): the strapdown base of E2 v5 (E5X_STEP)
end
if any(strcmp(tag, {'c0d', 'c0e'}))
    % C0_criteria.md Section 7: the oracle's log (P3N_RESULT r.oracle): reads of the state, the read time, steps with the future wind and the steps expected (k_end - k_read + 1),
    % errors of the filter to the truth at the read (m, m/s, rad), the wind written minus the truth's wind of the instant, the largest wind error after an O-full write (m/s)
    hd = [hd, {'oracle_present', 'oracle_n_read', 'oracle_t_read', 'oracle_n_future', 'oracle_n_out', 'oracle_e_p', 'oracle_e_v', 'oracle_e_att', 'oracle_dw', 'oracle_ew_post'}];
end
% vel_fused: fc.vel of the flyer's configuration (config/p3n_flyers.m), 1 / 0; written for every readable flight (DG_dev_criteria.md Section 10)
vf = struct();
v3f = struct();
sf = struct();
for i = 1:numel(flyers)
    fc = p3n_flyers(flyers{i}, pw, p3);
    vf.(flyers{i}) = double(isfield(fc, 'vel') && isequal(logical(fc.vel), true));
    v3f.(flyers{i}) = double(isfield(fc, 'post') && isstruct(fc.post) && isfield(fc.post, 'e2_v3') && isequal(logical(fc.post.e2_v3), true));
    sf.(flyers{i}) = double(isfield(fc, 'strap') && isequal(logical(fc.strap), true));
end
rows = {};
for sd = seeds(:).'
    for i = 1:numel(flyers)
        rows(end + 1, :) = flight_row(tag, od, flyers{i}, sd, hd, ev_names, g1, ref_dir, ref_tag, vf.(flyers{i}), v3f.(flyers{i}), sf.(flyers{i})); %#ok<AGROW>
    end
end
T = [hd; rows];
fid = fopen(fullfile(od, [tag '_flights.csv']), 'w');
assert(fid > 0, 's5_check:file', 'cannot write the flights table in %s', od);
for i = 1:size(T, 1)
    fprintf(fid, '%s\n', strjoin(cellfun(@cellstr_of, T(i, :), 'UniformOutput', false), ','));
end
fclose(fid);
n = p3n_export(od, fullfile(od, [tag '_features.csv']), [20 50], tag, 'entry', flyers, is2, segset);
if strcmp(tag, 's8')
    p3n_export(od, fullfile(od, 's8_tol.csv'), [10 30 40], tag, 'entry', flyers, is2, segset);   % CHECK: corridor widths of table T6 (S78_criteria.md Section 20 item 6)
end
if strcmp(tag, 'spd')
    p3n_export(od, fullfile(od, 'spd_corr.csv'), [20 50], tag, 'entry', flyers, is2, segset, true);   % SPEED_criteria.md Section 4: leaving the corridor counts as lost (the judged table)
    spd_plan(od, fullfile(od, 'spd_plan.csv'), tag, seeds, flyers);
end
fprintf('s5_check %s: %d expected flights, %d files, %d entered with an export row; tables in %s\n', tag, size(rows, 1), ...
    sum(cell2mat(rows(:, strcmp(hd, 'exists')))), n, od);
end

function row = flight_row(tag, od, fl, sd, hd, ev_names, g1, ref_dir, ref_tag, vel_fused, v3_flag, strap_flag)
% one expected flight: every column of hd, NaN / '' where the file or the field is absent
R = cell2struct(cell(1, numel(hd)), hd, 2);
for k = 1:numel(hd)
    R.(hd{k}) = NaN;
end
R.tag = tag;
R.seed = sd;
R.flyer = fl;
R.nonentry_class = '';
R.last_event = '';
R.mode = '';
R.commit = '';
R.exists = 0;
R.readable = 0;
f = fullfile(od, sprintf('%s_%s_%d.mat', tag, fl, sd));
if exist(f, 'file') == 2
    R.exists = 1;
    try
        Z = load(f);
        r = Z.r;
        R.readable = 1;
    catch
        r = [];
    end
    if R.readable
        R = fill_row(R, r, ev_names, g1);
        R.vel_fused = vel_fused;
        if isfield(R, 'v3_flag')
            R.v3_flag = v3_flag;
            if R.entered == 1 && v3_flag == 1 && isfield(r, 'env') && isfield(r.env, 'v3_Tw')
                R.v3_Tw = r.env.v3_Tw;      % NaN stays NaN for a flyer without the v3 branch and for a non-entry
            end
        end
        if isfield(R, 'strap_flag')
            R.strap_flag = strap_flag;      % built flag from the configuration (V5 check M8); whether it took effect is judged by the evaluator from the stop-distance curves
        end
        if isfield(R, 'oracle_present')
            R = oracle_fields(R, r);
        end
        if ~isempty(ref_dir)
            fr = fullfile(ref_dir, sprintf('%s_%s_%d.mat', ref_tag, fl, sd));
            if exist(fr, 'file') == 2
                Y = load(fr);
                R.det = double(isequaln(r.env, Y.r.env));
                if isfield(r, 'commit') && isfield(Y.r, 'commit')
                    R.det_same_commit = double(~isempty(r.commit) && strcmp(r.commit, Y.r.commit));
                end
            end
        end
    end
end
row = cell(1, numel(hd));
for k = 1:numel(hd)
    row{k} = R.(hd{k});
end
end

function R = oracle_fields(R, r)
% the oracle's read log of one flight (tag c0d); a real flyer's file has no r.oracle
R.oracle_present = double(isfield(r, 'oracle'));
if ~R.oracle_present
    return;
end
o = r.oracle;
R.oracle_n_read = o.n_read;
R.oracle_t_read = o.t_read;
R.oracle_n_future = o.n_future;
R.oracle_n_out = o.k_end - o.k_read + 1;
R.oracle_e_p = o.e_read(1);
R.oracle_e_v = o.e_read(2);
R.oracle_e_att = o.e_read(3);
R.oracle_dw = norm(o.w_read - o.wt_read);
R.oracle_ew_post = o.ew_post_max;
end

function R = fill_row(R, r, ev_names, g1)
% the fields of one readable flight file
R.regained = fld(r, 'regained', NaN);
R.entered = fld(r, 'entered', NaN);
R.out = fld(r, 'out', NaN);
if isfield(r, 'params') && isfield(r.params, 'mode')
    R.mode = r.params.mode;
end
if isfield(r, 'cfg_sim') && isstruct(r.cfg_sim)
    R.cfg_sim_n = numel(fieldnames(r.cfg_sim));
end
if isfield(r, 'commit')
    R.commit = r.commit;
end
R.wall = fld(r, 'wall', NaN);
R.frac_sat = fld(r, 'frac_sat', NaN);
R.frac_clamp = fld(r, 'frac_clamp', NaN);
ev = fld(r, 'events', struct());
for k = 1:numel(ev_names)
    R.(ev_names{k}) = fld(ev, ev_names{k}, NaN);
end
R.fallback = fld(ev, 'fallback', NaN);
R.n_loops = fld(ev, 'n_loops', NaN);
R.pass_cut = fld(ev, 'pass_cut', NaN);         % L18: seconds of the final pass cut at the last draw
R.reenter_cut = fld(ev, 'reenter_cut', NaN);   % L23: seconds of the re-entry window cut at the last draw
last = '';
for k = 1:numel(ev_names)
    if isfinite(R.(ev_names{k}))
        last = ev_names{k};
    end
end
R.last_event = last;
env = fld(r, 'env', struct());
% the settings of an akf3 flyer as built (S6 check A)
ak = fld(env, 'akf_set', []);
if isstruct(ak)
    for q = {'N_am', 'N_b', 'N_g', 'rho_am', 'rho_b', 'rho_g', 'n_iter', 'alpha0', 'dt', 'baro_every', 'gnss_every'}
        R.(['akf_' q{1}]) = fld(ak, q{1}, NaN);
    end
    nu = fld(ak, 'N_used', NaN(3, 1));
    if numel(nu) == 3
        R.akf_Nu_am = nu(1);
        R.akf_Nu_b = nu(2);
        R.akf_Nu_g = nu(3);
    end
end
% the 1 Hz log of check C1a: t, d, the error rows, the covariance rows, ez, Pz
R.log_finite = 0;
need = {'t', 'd', 'ev', 'Pp', 'ez', 'Pz'};
if all(isfield(env, need)) && ~isempty(env.t)
    ee = env.ev(3:4, :);
    pp = env.Pp(4:6, :);
    v = [env.t(:); env.d(:); ee(:); pp(:); env.ez(:); env.Pz(:)];
    R.log_finite = double(all(isfinite(v)));
    if isfield(env, 'e') && size(env.e, 2) >= 1
        R.e_first = env.e(2, 1);
    end
end
R.tilt_max = NaN;
if isfield(env, 'tilt') && ~isempty(env.tilt)
    R.tilt_max = max(env.tilt);
end
R = law_fields(R, env, g1);
% non-entry (C1): the class from the file; entered flights have none
ent = isequal(R.entered, 1) || isequal(R.entered, true);
R.entered = double(ent);
if ~ent
    if isnan(fld(r, 'out', NaN)) || ~isfield(r, 'regained')
        R.nonentry_class = 'unknown';
    elseif r.out
        R.nonentry_class = 'ended_early';
    elseif ~r.regained
        R.nonentry_class = 'not_regained';
    else
        R.nonentry_class = 'regained_not_entered';
    end
    R.regained = double(fld(r, 'regained', NaN) == 1);
    return;
end
R.regained = double(fld(r, 'regained', NaN) == 1);
if isfield(env, 'e') && isfield(env, 't') && isfinite(R.t_entry) && isfinite(fld(r, 't_loss', NaN))
    [~, j] = min(abs(env.t - (R.t_entry - r.t_loss)));
    R.e_entry = env.e(2, j);
end
% calibration (C2): the fit at the entry and the drag model held
cal = fld(env, 'e1cal', []);
R.cal_present = double(~isempty(cal));
if ~isempty(cal) && isfield(cal, 'ok')
    R.cal_ok = double(logical(cal.ok));
    R.cal_n = fld(cal, 'n', NaN);
    if R.cal_ok == 1
        R.dm_err = dm_error(fld(env, 'dm_entry', []), cal);
    end
end
end

function R = law_fields(R, env, g1)
% the E2 law and the filter's settings at the entry (C3, V); called for EVERY readable flight (a flight without an entry has an empty law:
% law_present 0, the law values and counts NaN, since P3N_LOG writes them at the entry only)
law = fld(env, 'e2law', []);
R.law_present = double(~isempty(law));
if ~isempty(law)
    R.law_sig = fld(law, 'sig', NaN);
    R.law_T = fld(law, 'T', NaN);
    R.law_q = fld(law, 'q', NaN);
end
nl = fld(env, 'n_law', []);
if numel(nl) == 2
    R.n_law_id = nl(1);
    R.n_law_app = nl(2);
end
em = fld(env, 'em_entry', []);
e0 = fld(env, 'em0', []);
if ~isempty(em) && ~isempty(e0)
    R.em_sig_h = em.sig_h;
    R.em_tau_h = em.tau_h;
    R.em_q_wbar = em.q_wbar;
    R.em_sig_v = em.sig_v;
    R.em_tau_v = em.tau_v;
    R.em_q_wz = em.q_wz;
    R.em_P39 = em.P39;
    R.em0_sig_h = e0.sig_h;
    R.em0_tau_h = e0.tau_h;
    R.em0_q_wbar = e0.q_wbar;
    R.em0_sig_v = e0.sig_v;
    R.em0_tau_v = e0.tau_v;
    if ~isempty(law)
        % the rule of E3G_POST (e3g_post.m:135-137): sig_h = max(sig, sig_floor), tau_h = T, q_wbar = max(q, e2_qfloor)
        R.c3a_err = max([rel(em.sig_h, max(law.sig, g1.sig_floor)), rel(em.tau_h, law.T), rel(em.q_wbar, max(law.q, g1.e2_qfloor))]);
    end
    R.c3_move = max([rel(em.sig_h, e0.sig_h), rel(em.tau_h, e0.tau_h), rel(em.q_wbar, e0.q_wbar)]);
    R.v_err = max([rel(em.sig_v, e0.sig_v), rel(em.tau_v, e0.tau_v)]);
end
end

function e = dm_error(dm, cal)
% C2c: worst relative difference between the drag model held at the entry and the calibrated one
e = NaN;
if isempty(dm) || ~isstruct(dm)
    return;
end
if isfield(dm, 'D2')
    % e3x / akf3: the horizontal 2 x 2 blocks of em.dm, per unit mass x m (E3G_CAL_APPLY)
    m = dm.m;
    switch cal.form
        case 'Q'
            D1 = zeros(2);
            D2 = diag(cal.c(:)*m);
        case 'M'
            D1 = diag(cal.c(:, 1)*m);
            D2 = diag(cal.c(:, 2)*m);
        otherwise
            D1 = diag(cal.c(:)*m);
            D2 = zeros(2);
    end
    e = max([rel(dm.D1(1:2, 1:2), D1); rel(dm.D2(1:2, 1:2), D2)]);
elseif isfield(dm, 'bcoef')
    % e3p: BCOEF = 0.5 rho / c (quadratic part, 0 where c <= 0), MCOEF the mean linear part (E3P_CAL_MAP)
    switch cal.form
        case 'Q'
            cq = cal.c(:);
            mc = 0;
        case 'M'
            cq = cal.c(:, 2);
            mc = mean(cal.c(:, 1));
        otherwise
            cq = zeros(2, 1);
            mc = mean(cal.c(:));
    end
    bc = zeros(2, 1);
    pos = cq > 0;
    bc(pos) = 0.5*dm.rho./cq(pos);
    e = max([rel(dm.bcoef(:), bc); rel(dm.mcoef, mc)]);
end
end

function r = rel(a, b)
% elementwise |a - b| / |b|, 0 where both are 0; the worst over the elements
d = abs(a(:) - b(:));
s = abs(b(:));
q = zeros(size(d));
k = d > 0;
q(k) = d(k)./max(s(k), 1e-300);
r = max([q; 0]);
if any(isnan(d))
    r = NaN;
end
end

function v = fld(s, name, default)
% field of a struct, default when absent
if isstruct(s) && isfield(s, name)
    v = s.(name);
else
    v = default;
end
end

function s = cellstr_of(v)
% one CSV cell: text as is, numbers with 17 significant digits, empty numbers as NaN
if ischar(v)
    s = v;
elseif isempty(v)
    s = 'NaN';
elseif islogical(v)
    s = sprintf('%d', v);
else
    s = sprintf('%.17g', v(1));
end
end
