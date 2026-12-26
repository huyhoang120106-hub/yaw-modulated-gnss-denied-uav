% TEST_P3N_S5CHECK Stage S5 (S5_criteria.md Section 5 item 6, bug L13): CHECKS/S5_CHECK on planted flight files. The clean set (5 flyers x
%   2 seeds, written in the preamble) reads back with the hand values; each planted violation shows in its column (a file removed, a
%   log with a NaN, a law that did not reach the filter, a calibration not applied, a setup override, the non-entry classes, a
%   different run for the determinism check). The judgement (thresholds) is S5_EVAL.PY, tested by experiments/ml/test_s5_eval.py.
% Seeds: the segment table rows 92651 and 92701 as file names only; no random draw, no flight. Every %% section runs alone under
% runtests (bug L14): the clean set is built in the preamble, a section copies it before it plants a violation.
root = add_project_paths();
for d = {'wpr', 'wpn', 'p3d', 'p2'}
    addpath(fullfile(root, 'experiments', d{1}));
end
addpath(fullfile(root, 'checks'));
tdir = tempname();
mkdir(tdir);
cleandir = fullfile(tdir, 'clean');
mkdir(cleandir);
tag = 'zz';
seeds = [92651 92701];
flyers = {'e2cm', 'e0cm', 'iaer', 'e0p', 'e0p_def'};
ex = struct('seeds', seeds, 'flyers', {flyers});
p = params_default();
c0 = sk8_px4_params(p);
pw = wpn_sk8px4(p, wpr_params(p), c0, 'WORST');
g1 = e1g_params(pw, wpr_params(pw));
m = 2.5;                                   % TEST ONLY: the vehicle mass of the planted drag models
rho = 1.225;
cq = [0.04; 0.03];
for sd = seeds
    for i = 1:numel(flyers)
        fl = flyers{i};
        e = struct();
        e.t = 0:300;
        nt = numel(e.t);
        e.d = 5*e.t;
        e.pt = [5*e.t; zeros(1, nt)];
        e.ev = NaN(4, nt);
        e.ev(3, :) = 0.125*max(e.t - 100, 0);
        e.ev(4, :) = 0;
        e.Pp = NaN(6, nt);
        e.Pp(4, :) = 4;
        e.Pp(5, :) = 0;
        e.Pp(6, :) = 4;
        e.e = [NaN(1, nt); abs(e.ev(3, :))];
        e.e(2, 1) = 1.5;                   % the horizontal error at the first loss
        e.kd = NaN(4, nt);
        e.kd(3, :) = 1;
        e.kd(4, :) = 1;
        e.ez = 0.5*ones(1, nt);
        e.Pz = [4*ones(1, nt); zeros(2, nt)];
        e.tilt = 0.1*ones(1, nt);
        e.dn0 = [0.3; 0.4];
        e.ram0 = [0.5; 0.6];
        e.gust0 = [0.7; 0.8];
        e.akf = [];
        e.e2law_v = [];
        e.e2law = [];
        e.e1cal = [];
        e.n_law = [0 0];
        nan7 = struct('sig_h', NaN, 'tau_h', NaN, 'q_wbar', NaN, 'sig_v', NaN, 'tau_v', NaN, 'q_wz', NaN, 'P39', NaN);
        e.em_entry = nan7;
        e.em0 = nan7;
        build = struct('sig_h', 0.8, 'tau_h', 10, 'q_wbar', 0.01, 'sig_v', 0.4, 'tau_v', 5, 'q_wz', 0, 'P39', 0);
        calok = struct('ok', true, 'form', 'Q', 'c', cq, 'sig_rel', [0.05; 0.06], 'rmse_hold', [0.1 0.2], 'w', [0.1; 0.2], 'n', 150);
        dm3 = struct('d0', zeros(3, 1), 'D1', zeros(3), 'D2', diag([cq*m; 0.3]), 'm', m);
        switch fl
            case 'e2cm'
                e.e1cal = calok;
                lsig = 1.5;
                lq = 0.05;
                if sd == seeds(2)
                    lsig = 0.01;                 % below the floors of E3G_POST: the filter holds the floors, not the law
                    lq = 1e-4;
                end
                e.e2law = struct('sig', lsig, 'T', 20, 'q', lq, 'sn', 0.1);
                e.em0 = build;
                e.em_entry = build;
                e.em_entry.sig_h = max(lsig, g1.sig_floor);
                e.em_entry.tau_h = 20;
                e.em_entry.q_wbar = max(lq, g1.e2_qfloor);
                e.n_law = [4 4];
                e.dm_entry = dm3;
            case 'e0cm'
                e.e1cal = calok;
                e.e2law = struct('sig', 1.5, 'T', 20, 'q', 0.05, 'sn', 0.1);
                e.em0 = build;
                e.em_entry = build;
                e.n_law = [4 0];
                e.dm_entry = dm3;
            case 'iaer'
                e.e1cal = calok;
                e.em0 = build;
                e.em_entry = build;
                e.akf = struct('mode', 'iaer', 'R_am', [1; 2; 3], 'R_b', 4, 'R_g', [5; 6; 7], 'n', [1; 1; 1]);
                e.akf_set = struct('mode', 'iaer', 'N_am', 100, 'N_b', 100, 'N_g', 100, 'rho_am', 0.75, 'rho_b', 0.5, 'rho_g', 0.25, 'n_iter', 2, ...
                    'alpha0', 1, 'N_used', [100; 100; 100], 'dt', 0.005, 'baro_every', 20, 'gnss_every', 40);   % TEST ONLY values (S6 check A columns)
                e.dm_entry = dm3;
            case 'e0p'
                e.e1cal = calok;
                e.e1cal.used = 'cal';
                e.dm_entry = struct('bcoef', 0.5*rho./cq, 'mcoef', 0, 'rho', rho);
            otherwise
                e.dm_entry = struct('bcoef', [13.5; 17.3], 'mcoef', 0, 'rho', rho);
        end
        r = struct('seed', sd, 'flyer', fl, 'bank', {{fl}}, 't_loss', 100, 'params', struct('mode', 'flyer'), 'regained', true, ...
            'entered', true, 'out', false, 'cfg_sim', struct(), 'commit', 'abc123', 'wall', 100, 'frac_sat', 0.25, 'frac_clamp', 0.5);
        r.events = struct('t_loss', 100, 't_det', 102, 't_regain', 140, 't_back', 145, 't_f8', 170, 't_runup', 400, 't_cal_end', 410, ...
            't_entry', 450, 'fallback', false, 'n_loops', 4);
        r.env = e;
        r.mis.mr = struct('man', 0, 't_det', 102, 'regained', true, 't_regain', 140, 'emax_ret', NaN, 'entered', true, 't_entry', 100 + 100, ...
            'T_relearn', 180, 'S', struct('env', e), 'leg', 'nm', 'err', struct('ba', NaN), 'fallback', false);
        save(fullfile(cleandir, sprintf('%s_%s_%d.mat', tag, fl, sd)), 'r', '-v7');
    end
end

%% 1 the clean set reads back with the hand values
od = fullfile(tdir, 'a');
copyfile(cleandir, od);
T = s5_check(tag, od, '', '', ex);
hd = T(1, :);
rows = T(2:end, :);
assert(size(rows, 1) == 10);
cv = @(name, k) rows{k, strcmp(hd, name)};
for k = 1:10
    assert(cv('exists', k) == 1 && cv('readable', k) == 1 && cv('log_finite', k) == 1 && cv('entered', k) == 1 && cv('regained', k) == 1);
    assert(isempty(cv('nonentry_class', k)) && strcmp(cv('mode', k), 'flyer') && cv('cfg_sim_n', k) == 0 && cv('out', k) == 0);
    assert(strcmp(cv('commit', k), 'abc123') && cv('wall', k) == 100 && cv('n_loops', k) == 4 && cv('fallback', k) == 0);
    assert(cv('e_first', k) == 1.5 && cv('tilt_max', k) == 0.1 && cv('frac_sat', k) == 0.25 && cv('frac_clamp', k) == 0.5);
    assert(cv('t_loss', k) == 100 && cv('t_entry', k) == 450 && cv('t_cal_end', k) == 410 && strcmp(cv('last_event', k), 't_entry'));
end
assert(strcmp(cv('flyer', 1), 'e2cm') && cv('seed', 1) == 92651 && strcmp(cv('flyer', 6), 'e2cm') && cv('seed', 6) == 92701);
% e2cm: the law with the floors equals the filter's settings; they moved from the build; reading A: the vertical slots stay
assert(cv('c3a_err', 1) <= 1e-15 && cv('c3_move', 1) > 1e-6 && cv('v_err', 1) == 0 && cv('n_law_app', 1) == 4 && cv('n_law_id', 1) == 4);
assert(cv('em_q_wz', 1) == 0 && cv('em_P39', 1) == 0 && cv('law_present', 1) == 1 && cv('law_sig', 1) == 1.5);
assert(cv('c3a_err', 6) <= 1e-15 && cv('law_sig', 6) == 0.01 && cv('em_sig_h', 6) == g1.sig_floor && cv('em_q_wbar', 6) == g1.e2_qfloor, ...
    'a law below the floors: the filter holds the floors');
% the settings of an akf3 flyer (S6 check A): read from env.akf_set; NaN for the flyers without one
for k = [3 8]
    assert(cv('akf_N_am', k) == 100 && cv('akf_N_b', k) == 100 && cv('akf_N_g', k) == 100 && cv('akf_Nu_g', k) == 100 && cv('akf_n_iter', k) == 2);
    assert(cv('akf_rho_am', k) == 0.75 && cv('akf_rho_g', k) == 0.25 && cv('akf_alpha0', k) == 1 && cv('akf_dt', k) == 0.005 ...
        && cv('akf_baro_every', k) == 20 && cv('akf_gnss_every', k) == 40);
end
assert(isnan(cv('akf_N_am', 1)) && isnan(cv('akf_Nu_am', 1)) && isnan(cv('akf_dt', 4)) && isnan(cv('akf_N_g', 5)));
% e0cm: law identified, filter at its build values
assert(cv('law_present', 2) == 1 && cv('c3_move', 2) == 0 && cv('n_law_id', 2) == 4 && cv('n_law_app', 2) == 0);
% calibration: cal_ok 1, n 150, the drag model is the calibrated one; the competitors have no law
assert(cv('cal_present', 3) == 1 && cv('cal_ok', 3) == 1 && cv('cal_n', 3) == 150 && cv('dm_err', 3) == 0 && cv('law_present', 3) == 0);
assert(cv('dm_err', 1) == 0 && cv('dm_err', 4) <= 1e-15, 'e0p: BCOEF = 0.5 rho / c');
assert(isnan(cv('em_sig_h', 4)) && isnan(cv('c3_move', 4)) && cv('n_law_app', 4) == 0);
assert(cv('cal_present', 5) == 0 && isnan(cv('cal_ok', 5)) && isnan(cv('dm_err', 5)));
assert(isnan(cv('det', 1)) && isnan(cv('det_same_commit', 1)), 'no reference: D is not evaluated');
% the features table: one row per flight, with cal_ok
fid = fopen(fullfile(od, [tag '_features.csv']));
hf = strsplit(strtrim(fgetl(fid)), ',');
nrow = 0;
while ischar(fgetl(fid))
    nrow = nrow + 1;
end
fclose(fid);
assert(nrow == 10 && strcmp(hf{end}, 'cal_ok'));
assert(exist(fullfile(od, [tag '_flights.csv']), 'file') == 2);
txt = fileread(fullfile(od, [tag '_flights.csv']));
assert(numel(strfind(txt, char(10))) == 11);

%% 2 a missing file is a row with exists 0, the other flights are unchanged
od = fullfile(tdir, 'b');
copyfile(cleandir, od);
delete(fullfile(od, sprintf('%s_e0cm_%d.mat', tag, seeds(2))));
T = s5_check(tag, od, '', '', ex);
hd = T(1, :);
rows = T(2:end, :);
k = find(strcmp(rows(:, strcmp(hd, 'flyer')), 'e0cm') & cell2mat(rows(:, strcmp(hd, 'seed'))) == seeds(2));
assert(numel(k) == 1 && rows{k, strcmp(hd, 'exists')} == 0 && rows{k, strcmp(hd, 'readable')} == 0);
assert(sum(cell2mat(rows(:, strcmp(hd, 'exists')))) == 9);

%% 3 a non-finite value in the 1 Hz log (C1a)
od = fullfile(tdir, 'c');
copyfile(cleandir, od);
f = fullfile(od, sprintf('%s_iaer_%d.mat', tag, seeds(1)));
Z = load(f);
r = Z.r;
r.env.Pp(4, 50) = NaN;
save(f, 'r', '-v7');
T = s5_check(tag, od, '', '', ex);
hd = T(1, :);
rows = T(2:end, :);
lf = cell2mat(rows(:, strcmp(hd, 'log_finite')));
assert(lf(3) == 0 && sum(lf) == 9, 'only the planted file has a non-finite log');

%% 3b a fit that is not ok: cal_ok 0, no drag-model comparison
od = fullfile(tdir, 'c2');
copyfile(cleandir, od);
f = fullfile(od, sprintf('%s_iaer_%d.mat', tag, seeds(1)));
Z = load(f);
r = Z.r;
r.env.e1cal = struct('ok', false, 'form', '', 'c', [NaN; NaN], 'sig_rel', [NaN; NaN], 'rmse_hold', [NaN NaN], 'w', [NaN; NaN], 'n', 40);
r.mis.mr.S.env = r.env;
save(f, 'r', '-v7');
T = s5_check(tag, od, '', '', ex);
hd = T(1, :);
rows = T(2:end, :);
assert(rows{3, strcmp(hd, 'cal_ok')} == 0 && rows{3, strcmp(hd, 'cal_n')} == 40 && isnan(rows{3, strcmp(hd, 'dm_err')}) && rows{3, strcmp(hd, 'cal_present')} == 1);
assert(all(cell2mat(rows([1 2 8], strcmp(hd, 'cal_ok'))) == 1));

%% 4 the law did not reach the filter, the calibration was not applied (C3a, C2c)
od = fullfile(tdir, 'd');
copyfile(cleandir, od);
f = fullfile(od, sprintf('%s_e2cm_%d.mat', tag, seeds(1)));
Z = load(f);
r = Z.r;
r.env.em_entry = r.env.em0;                  % planted: the filter stayed nominal
r.env.dm_entry.D2(1, 1) = 1.01*r.env.dm_entry.D2(1, 1);   % planted: a 1 % wrong drag model
save(f, 'r', '-v7');
f = fullfile(od, sprintf('%s_e0p_%d.mat', tag, seeds(1)));
Z = load(f);
r = Z.r;
r.env.dm_entry.bcoef(2) = 2*r.env.dm_entry.bcoef(2);     % planted: the coefficient of the nominal law kept
save(f, 'r', '-v7');
T = s5_check(tag, od, '', '', ex);
hd = T(1, :);
rows = T(2:end, :);
cv = @(name, k) rows{k, strcmp(hd, name)};
assert(cv('c3_move', 1) == 0 && cv('c3a_err', 1) > 1e-3, 'e2cm: em = build, far from the law');
assert(cv('dm_err', 1) > 5e-3 && cv('dm_err', 1) < 2e-2, 'a 1 %% change of D2 is a 1 %% dm_err');
assert(cv('dm_err', 4) > 0.5, 'e0p: BCOEF doubled');
assert(cv('c3a_err', 6) <= 1e-15 && cv('dm_err', 6) == 0, 'the unplanted seed is unchanged');

%% 5 a setup override and a non-flyer mode are recorded (C4c)
od = fullfile(tdir, 'e');
copyfile(cleandir, od);
f = fullfile(od, sprintf('%s_iaer_%d.mat', tag, seeds(1)));
Z = load(f);
r = Z.r;
r.cfg_sim = struct('t_loss', 14.013);
r.params.mode = 'truth';
save(f, 'r', '-v7');
T = s5_check(tag, od, '', '', ex);
hd = T(1, :);
rows = T(2:end, :);
assert(rows{3, strcmp(hd, 'cfg_sim_n')} == 1 && strcmp(rows{3, strcmp(hd, 'mode')}, 'truth'));
assert(all(cell2mat(rows([1 2 4:10], strcmp(hd, 'cfg_sim_n'))) == 0));

%% 6 the non-entry classes (C1)
od = fullfile(tdir, 'f');
copyfile(cleandir, od);
cls = {'not_regained', 'ended_early', 'regained_not_entered', 'unknown'};
fls = {'e2cm', 'e0cm', 'iaer', 'e0p'};
for i = 1:4
    f = fullfile(od, sprintf('%s_%s_%d.mat', tag, fls{i}, seeds(1)));
    Z = load(f);
    r = Z.r;
    r.entered = false;
    switch cls{i}
        case 'not_regained'
            r.regained = false;
            r.mis.mr = r.mis.mr([]);
        case 'ended_early'
            r.regained = true;
            r.out = true;
            r.mis.mr.entered = false;
        case 'regained_not_entered'
            r.regained = true;
            r.mis.mr.entered = false;
        otherwise
            r = rmfield(r, 'out');           % no event, no flag: the class cannot be read from the file
            r.mis.mr.entered = false;
    end
    r.events.t_entry = NaN;
    save(f, 'r', '-v7');
end
T = s5_check(tag, od, '', '', ex);
hd = T(1, :);
rows = T(2:end, :);
for i = 1:4
    assert(strcmp(rows{i, strcmp(hd, 'nonentry_class')}, cls{i}) && rows{i, strcmp(hd, 'entered')} == 0, 'class %s', cls{i});
    assert(strcmp(rows{i, strcmp(hd, 'last_event')}, 't_cal_end'), 'last event reached');
end
assert(all(cellfun(@isempty, rows(5:10, strcmp(hd, 'nonentry_class')))));
nr = fopen(fullfile(od, [tag '_features.csv']));
fgetl(nr);
nfeat = 0;
while ischar(fgetl(nr))
    nfeat = nfeat + 1;
end
fclose(nr);
assert(nfeat == 6, 'a non-entering flight writes no export row');

%% 7 determinism against a reference run (D)
od = fullfile(tdir, 'g');
copyfile(cleandir, od);
rd = fullfile(tdir, 'ref');
mkdir(rd);
for sd = seeds
    for i = 1:numel(flyers)
        Z = load(fullfile(cleandir, sprintf('%s_%s_%d.mat', tag, flyers{i}, sd)));
        r = Z.r;
        save(fullfile(rd, sprintf('rf_%s_%d.mat', flyers{i}, sd)), 'r', '-v7');
    end
end
f = fullfile(rd, sprintf('rf_e0cm_%d.mat', seeds(2)));
Z = load(f);
r = Z.r;
r.env.d(10) = r.env.d(10) + 1e-9;           % planted: one flight differs in the last bits of one sample
r.commit = 'other';
save(f, 'r', '-v7');
T = s5_check(tag, od, rd, 'rf', ex);
hd = T(1, :);
rows = T(2:end, :);
dt_ = cell2mat(rows(:, strcmp(hd, 'det')));
ds_ = cell2mat(rows(:, strcmp(hd, 'det_same_commit')));
k = find(strcmp(rows(:, strcmp(hd, 'flyer')), 'e0cm') & cell2mat(rows(:, strcmp(hd, 'seed'))) == seeds(2));
assert(dt_(k) == 0 && sum(dt_) == 9, 'only the planted flight differs');
assert(ds_(k) == 0 && sum(ds_) == 9);
rmdir(tdir, 's');
disp('test_p3n_s5check: pass');
