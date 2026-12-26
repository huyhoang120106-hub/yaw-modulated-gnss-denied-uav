% TEST_P3N_DG2CHECK Stage DG2 (DG2_criteria.md Section 12): CHECKS/S5_CHECK with tag 'dg2', the export columns wh_n / wh_e, the flight logger field v3_Tw.
%   1  the tag 'dg2' names the 704 expected flights (64 DG2_SEEDS x 11 flyers in the ticket's order), the header holds every column DG2_EVAL.PY requires
%   2  a short real flight set (e2cm3 = E2 v3, e2cm2 = E2 v2; scripted short mission, TEST ONLY values): v3_flag 1 / 0, v3_Tw > 0 and finite for the
%      e2cm3 entry (E3G_POST's T_w, the v3_shape default), NaN for e2cm2; the export has wh_n, wh_e after cal_ok
%   3  planted env: wh_n, wh_e = the mean of env.wind_hat(1:2, .) over the 10 s up to the entry (window from p3n_export_params), not the first sample after;
%      no sample in the window -> NaN; no wind_hat -> NaN
%   4  the old tags' export is byte-identical: wh = false (default) writes the old header and rows, wh = true only appends two columns after cal_ok
%   5  static scan: the export code (p3n_export, p3n_export_eval, p3n_export_params) never reads env.tilt (truth); s5_check's old tilt_max column of
%      the flights table is not an export column and is untouched
% Seed: 92833 (dev block 92801-92850, mechanics only; no other file of tests / experiments / analysis / config / checks / ci names it). TEST ONLY values shorten the mission.
% No flight on GitHub, no seed 93xxx / 94xxx. Every %% section runs alone under runtests (bug L14, L22, L26): shared variables are set in the preamble,
% the flights are flown there once.
root = add_project_paths();
for d = {'wpr', 'wpn', 'p3d', 'p2'}
    addpath(fullfile(root, 'experiments', d{1}));
end
addpath(fullfile(root, 'checks'));
p = params_default();
c = sk8_px4_params(p);
pw = wpn_sk8px4(p, wpr_params(p), c, 'WORST');
p3 = p3_sk8px4(p3_params(pw), c);
mp = p3_mission_params(pw, p3);
n3 = p3n_params(pw, p3);
xp = p3n_export_params();
wind = struct('mean', [-2; 1; 0], 'sigma_u', 0.5);
cfg = struct('mode', 'flyer', 'c', c, 'T_draw', 230, 'wind', wind, 'wind_nom', struct('mean', [-2; 1; 0], 'sigma', 0.5), ...
    't_loss', 110.013, 'cal_sweep', 0, 'pre_fig8', false, 'traj', struct('t_start', 2, 't_stop', 6), ...      % TEST ONLY: short mission
    'mis', struct('Tfwd', 5, 'loops', [1 1], 'horizon', 10, 'back', 10, 'cal_tail', 2, 'f8_amp', 2));
seed = 92833;
tag = 'dg2';
fl2 = {'e2cm3', 'e2cm2'};
ex = struct('seeds', seed, 'flyers', {fl2});
tdir = tempname();
mkdir(tdir);
cleandir = fullfile(tdir, 'clean');
mkdir(cleandir);
for i = 1:2
    C0 = struct('p', pw, 'p3', p3, 'mp', mp, 'n3', n3, 'seg', [], 'cfg', cfg);
    R = p3n_mission(C0, seed, fl2{i});
    r = p3n_result(R, fl2{i}); %#ok<NASGU>
    save(fullfile(cleandir, sprintf('%s_%s_%d.mat', tag, fl2{i}, seed)), 'r', '-v7');
end
% the required columns of DG2_EVAL.PY (its own constants, read from the file: DG_EVAL's REQ_FLIGHT_COLS + v3_flag, v3_Tw; FEAT_COLS)
txt = fileread(fullfile(root, 'experiments', 'ml', 'dg_eval.py'));
tk = regexp(txt, 'REQ_FLIGHT_COLS = \(([^)]*)\)', 'tokens', 'once');
assert(~isempty(tk), 'REQ_FLIGHT_COLS not found in dg_eval.py');
req = regexp(tk{1}, '''([^'']+)''', 'tokens');
req = cellfun(@(x) x{1}, req, 'UniformOutput', false);
txt2 = fileread(fullfile(root, 'experiments', 'ml', 'dg2_eval.py'));
tk2 = regexp(txt2, 'REQ_FLIGHT_COLS = D\.REQ_FLIGHT_COLS \+ \(([^)]*)\)', 'tokens', 'once');
assert(~isempty(tk2), 'the extra REQ_FLIGHT_COLS not found in dg2_eval.py');
req = [req, cellfun(@(x) x{1}, regexp(tk2{1}, '''([^'']+)''', 'tokens'), 'UniformOutput', false)];
tk3 = regexp(txt2, 'FEAT_COLS = \(([^)]*)\)', 'tokens', 'once');
assert(~isempty(tk3), 'FEAT_COLS not found in dg2_eval.py');
reqf = cellfun(@(x) x{1}, regexp(tk3{1}, '''([^'']+)''', 'tokens'), 'UniformOutput', false);
assert(numel(req) >= 22 && any(strcmp(req, 'v3_Tw')) && any(strcmp(reqf, 'wh_e')));
% the planted env of sections 3 and 4: t = 0:300 s after the first loss, the entry at te = 100 s, the estimated wind (N, E) = [t; -2 t] / 100
te = 100;
e = struct();
e.t = 0:300;
nt = numel(e.t);
e.d = 5*e.t;
e.pt = [5*e.t; zeros(1, nt)];
e.ev = NaN(4, nt);
e.ev(3, :) = 0.125*max(e.t - te, 0);
e.ev(4, :) = 0;
s = 2 + 0.05*max(e.t - te, 0);
e.Pp = NaN(6, nt);
e.Pp(4, :) = s.^2;
e.Pp(5, :) = 0;
e.Pp(6, :) = s.^2;
e.e = [NaN(1, nt); abs(e.ev(3, :))];
e.kd = NaN(4, nt);
e.kd(3, :) = 1.1;
e.kd(4, :) = 0.9;
e.ez = 0.5*ones(1, nt);
e.Pz = [4*ones(1, nt); zeros(2, nt)];
e.wind_hat = [e.t/100; -2*e.t/100; zeros(1, nt)];
e.dn0 = [0.3; 0.4];
e.ram0 = [0.5; 0.6];
e.gust0 = [0.7; 0.8];
e.e1cal = [];
e.e2law = [];
e.e2law_v = [];
e.akf = [];
tab = p3n_seg_table(fullfile(root, 'data', 's3_segments.csv'));

%% 1 the expected set of the tag
od = fullfile(tdir, 'a');
mkdir(od);
T = s5_check(tag, od);
hd = T(1, :);
assert(size(T, 1) == 705, 'dg2: 64 seeds x 11 flyers = 704 rows');
fl = T(2:end, strcmp(hd, 'flyer'));
assert(isequal(unique(fl).', sort({'e2cm3', 'e0cm3', 'e2cm2', 'iaer2', 'iaert2', 'iaer1002', 'iaert1002', 'vb2', 'vbt2', 'e0p', 'e0p_def'})));
assert(isequal(fl(1:11).', {'e2cm3', 'e0cm3', 'e2cm2', 'iaer2', 'iaert2', 'iaer1002', 'iaert1002', 'vb2', 'vbt2', 'e0p', 'e0p_def'}), 'the ticket order');
assert(isequal(cell2mat(T(2:end, strcmp(hd, 'seed'))).', reshape(repmat(dg2_seeds(), 11, 1), 1, [])));
assert(all(ismember(req, hd)), 'every column dg2_eval.py requires is in the header');
assert(all(strcmp(T(2:end, strcmp(hd, 'tag')), 'dg2')));
assert(all(cell2mat(T(2:end, strcmp(hd, 'exists'))) == 0));
assert(all(isnan(cell2mat(T(2:end, strcmp(hd, 'v3_flag')))) ) && all(isnan(cell2mat(T(2:end, strcmp(hd, 'v3_Tw'))))), 'no file: v3_flag and v3_Tw NaN');
assert(isequal(hd(end - 1:end), {'v3_flag', 'v3_Tw'}));

%% 2 two real short flights: v3_flag, v3_Tw and the export columns
od = fullfile(tdir, 'b');
copyfile(cleandir, od);
T = s5_check(tag, od, '', '', ex);
hd = T(1, :);
assert(all(ismember(req, hd)) && size(T, 1) == 3);
cv = @(name, k) T{k + 1, strcmp(hd, name)};
assert(strcmp(cv('flyer', 1), 'e2cm3') && strcmp(cv('flyer', 2), 'e2cm2') && cv('readable', 1) == 1 && cv('readable', 2) == 1);
assert(cv('v3_flag', 1) == 1 && cv('v3_flag', 2) == 0, 'v3_flag: e2cm3 has fc.post.e2_v3, e2cm2 not');
assert(isnan(cv('v3_Tw', 2)), 'v3_Tw NaN for the v2 flyer');
fprintf('test_p3n_dg2check 2: entered e2cm3 %d, e2cm2 %d, law_present %d, v3_Tw(e2cm3) = %g\n', cv('entered', 1), cv('entered', 2), cv('law_present', 1), cv('v3_Tw', 1));
if cv('entered', 1) == 1 && cv('law_present', 1) == 1
    assert(isfinite(cv('v3_Tw', 1)) && cv('v3_Tw', 1) > 0, 'v3_Tw is the T_w of the law update at the entry');
else
    assert(isnan(cv('v3_Tw', 1)) || cv('v3_Tw', 1) > 0);
end
if cv('entered', 2) == 1 && cv('law_present', 2) == 1
    assert(isfinite(cv('law_sig', 2)));
end
fid = fopen(fullfile(od, [tag '_features.csv']));
hf = strsplit(strtrim(fgetl(fid)), ',');
fclose(fid);
assert(isequal(hf(end - 2:end), {'cal_ok', 'wh_n', 'wh_e'}), 'wh_n, wh_e after cal_ok');
assert(all(ismember(reqf, hf)));
% the flights table of a non-entry of the v3 flyer: v3_flag kept, v3_Tw NaN
od = fullfile(tdir, 'c');
copyfile(cleandir, od);
f = fullfile(od, sprintf('%s_e2cm3_%d.mat', tag, seed));
Z = load(f);
r = Z.r;
r.entered = false;
r.regained = true;
r.out = false;
save(f, 'r', '-v7');
T = s5_check(tag, od, '', '', ex);
hd = T(1, :);
assert(T{2, strcmp(hd, 'entered')} == 0 && T{2, strcmp(hd, 'v3_flag')} == 1 && isnan(T{2, strcmp(hd, 'v3_Tw')}), 'non-entry: v3_flag 1, v3_Tw NaN');

%% 3 planted env: wh_n, wh_e = the mean of the estimated wind over the pre-entry window
q = p3n_export_eval(e, 1, te, [20 50], 'p0', xp);
kp = find(e.t > te - xp.wh_win & e.t <= te);
assert(xp.wh_win == 10 && numel(kp) == 10);
want = mean(e.wind_hat(1:2, kp), 2).';
assert(max(abs(q.wh - want)) < 1e-12 && abs(q.wh(1) - 0.955) < 1e-12 && abs(q.wh(2) + 1.91) < 1e-12, 'wh = mean over t = 91..100');
assert(abs(q.wh(1) - e.wind_hat(1, find(e.t > te, 1))) > 0.01, 'not the first sample after the entry');
r = struct('seed', tab(1).seed, 'flyer', 'e3x0', 'bank', {{'e3x0'}}, 't_loss', 0, 'frac_sat', 0.25, 'frac_clamp', 0.5);
r.mis.mr = struct('man', 0, 't_det', 1, 'regained', true, 't_regain', 2, 'emax_ret', NaN, 'entered', true, 't_entry', te, ...
    'T_relearn', 180, 'S', struct('env', e), 'leg', 'nm', 'err', struct('ba', NaN), 'fallback', false);
od = fullfile(tdir, 'p');
mkdir(od);
save(fullfile(od, sprintf('pl_e3x0_%d.mat', tab(1).seed)), 'r', '-v7');
fx = fullfile(tdir, 'wh.csv');
assert(p3n_export(od, fx, [20 50], 'pl', 'entry', {'e3x0'}, true) == 1);
fid = fopen(fx);
hx = strsplit(strtrim(fgetl(fid)), ',');
vx = strsplit(strtrim(fgetl(fid)), ',');
fclose(fid);
assert(isequal(hx(end - 2:end), {'cal_ok', 'wh_n', 'wh_e'}) && numel(hx) == numel(vx));
col = @(name) str2double(vx{find(strcmp(hx, name), 1)});
assert(abs(col('wh_n') - 0.955) < 1e-5 && abs(col('wh_e') + 1.91) < 1e-5, 'the exported wh equals the planted window mean');
% the window is relative to the entry: an entry at 5 s has only t = 0..5 (6 samples)
q5 = p3n_export_eval(e, 1, 5, [20 50], 'p0', xp);
assert(abs(q5.wh(1) - mean(e.t(1:6))/100) < 1e-12);
% no sample up to the entry (entry before the first sample), and a log without wind_hat
e2 = e;
e2.t = e.t + 1000;
q0 = p3n_export_eval(e2, 1, 999, [20 50], 'p0', xp);
assert(all(isnan(q0.wh)), 'no sample in the window: NaN');
e3 = rmfield(e, 'wind_hat');
q3 = p3n_export_eval(e3, 1, te, [20 50], 'p0', xp);
assert(all(isnan(q3.wh)) && isfinite(q3.r95), 'no wind_hat: NaN');

%% 4 the old export is unchanged: default and wh = false give the same bytes, wh = true only appends
r = struct('seed', tab(1).seed, 'flyer', 'e3x0', 'bank', {{'e3x0'}}, 't_loss', 0, 'frac_sat', 0.25, 'frac_clamp', 0.5);
r.mis.mr = struct('man', 0, 't_det', 1, 'regained', true, 't_regain', 2, 'emax_ret', NaN, 'entered', true, 't_entry', te, ...
    'T_relearn', 180, 'S', struct('env', e), 'leg', 'nm', 'err', struct('ba', NaN), 'fallback', false);
od = fullfile(tdir, 'q');
mkdir(od);
save(fullfile(od, sprintf('pl_e3x0_%d.mat', tab(1).seed)), 'r', '-v7');
fa = fullfile(tdir, 'a.csv');
fb = fullfile(tdir, 'b.csv');
fc = fullfile(tdir, 'c.csv');
p3n_export(od, fa, [20 50], 'pl', 'entry', {'e3x0'});
p3n_export(od, fb, [20 50], 'pl', 'entry', {'e3x0'}, false);
p3n_export(od, fc, [20 50], 'pl', 'entry', {'e3x0'}, true);
ta = fileread(fa);
assert(strcmp(ta, fileread(fb)), 'wh = false is the default');
la = strsplit(strtrim(ta), '\n');
lc = strsplit(strtrim(fileread(fc)), '\n');
assert(numel(la) == 2 && numel(lc) == 2);
for i = 1:2
    assert(strncmp(lc{i}, la{i}, numel(la{i})) && strncmp(lc{i}(numel(la{i}) + 1:end), ',', 1), 'the old columns are a prefix of the new line');
end
assert(strcmp(lc{1}(numel(la{1}) + 1:end), ',wh_n,wh_e'));
assert(isempty(strfind(la{1}, 'wh_n')));

%% 5 static scan: the export never reads env.tilt (truth)
for f = {'experiments/p3d/p3n_export.m', 'experiments/p3d/p3n_export_eval.m', 'config/p3n_export_params.m'}
    code = regexprep(fileread(fullfile(root, f{1})), '%[^\n]*', '');       % comments dropped (the header names tilt as a truth warning)
    assert(isempty(regexp(code, 'tilt', 'once')), 'tilt (truth) is read in %s', f{1});
end
