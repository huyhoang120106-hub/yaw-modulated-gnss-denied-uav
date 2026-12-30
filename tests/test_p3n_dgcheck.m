% TEST_P3N_DGCHECK Stage DG (DG_dev_criteria.md Section 10): CHECKS/S5_CHECK with tag 'dg' writes the columns DG_EVAL.PY requires.
%   1  the tag 'dg' names the 600 expected flights (60 S6_SEEDS segments x 10 flyers), no file needed
%   2  a tiny real flight set (e2cm2 = E2 on the v2 base, e0p = PX4 class; scripted short mission, TEST ONLY values): the files are read back
%      with every column of DG_EVAL's REQ_FLIGHT_COLS present, vel_fused 1 for e2cm2 and 0 for e0p, the law fields finite for the e2cm2 entry
%   3  a clean non-entry (planted from the e0p file: entered false): the law fields are still written (law_present 0), vel_fused kept
%   4  a missing file: vel_fused NaN, the other flights unchanged
% Seed: 92813 (dev block 92801-92850, mechanics only, free in the ledger of decisions.md, 2026-12-13). Values marked TEST ONLY shorten the mission.
% No flight on GitHub, no seed 93xxx / 94xxx. Every %% section runs alone under runtests (bug L14, L22, L26): shared variables are set in
% the preamble, the flights are flown there once.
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
wind = struct('mean', [-2; 1; 0], 'sigma_u', 0.5);
cfg = struct('mode', 'flyer', 'c', c, 'T_draw', 230, 'wind', wind, 'wind_nom', struct('mean', [-2; 1; 0], 'sigma', 0.5), ...
    't_loss', 110.013, 'cal_sweep', 0, 'pre_fig8', false, 'traj', struct('t_start', 2, 't_stop', 6), ...      % TEST ONLY: short mission
    'mis', struct('Tfwd', 5, 'loops', [1 1], 'horizon', 10, 'back', 10, 'cal_tail', 2, 'f8_amp', 2));
cfgs = cfg;
cfgs.T_draw = 300;                           % TEST ONLY: room for the ret_max fallback, as test_p3n_s5log
cfgs.t_loss = 14.013;
seed = 92813;
tag = 'dg';
fl2 = {'e2cm2', 'e0p'};
ex = struct('seeds', seed, 'flyers', {fl2});
tdir = tempname();
mkdir(tdir);
cleandir = fullfile(tdir, 'clean');
mkdir(cleandir);
for i = 1:2
    if i == 1
        C0 = struct('p', pw, 'p3', p3, 'mp', mp, 'n3', n3, 'seg', [], 'cfg', cfg);
    else
        C0 = struct('p', pw, 'p3', p3, 'mp', mp, 'n3', n3, 'seg', [], 'cfg', cfgs);
    end
    R = p3n_mission(C0, seed, fl2{i});
    r = p3n_result(R, fl2{i}); %#ok<NASGU>
    save(fullfile(cleandir, sprintf('%s_%s_%d.mat', tag, fl2{i}, seed)), 'r', '-v7');
end
% the required columns of DG_EVAL.PY, read from the file itself
txt = fileread(fullfile(root, 'experiments', 'ml', 'dg_eval.py'));
tk = regexp(txt, 'REQ_FLIGHT_COLS = \(([^)]*)\)', 'tokens', 'once');
assert(~isempty(tk), 'REQ_FLIGHT_COLS not found in dg_eval.py');
req = regexp(tk{1}, '''([^'']+)''', 'tokens');
req = cellfun(@(x) x{1}, req, 'UniformOutput', false);
assert(numel(req) >= 20 && any(strcmp(req, 'vel_fused')));

%% 1 the expected set of the tag
od = fullfile(tdir, 'a');
mkdir(od);
T = s5_check(tag, od);
hd = T(1, :);
assert(size(T, 1) == 601, 'dg: 60 seeds x 10 flyers = 600 rows');
fl = T(2:end, strcmp(hd, 'flyer'));
assert(isequal(unique(fl).', sort({'e2cm2', 'e0cm2', 'iaer2', 'iaert2', 'iaer1002', 'iaert1002', 'vb2', 'vbt2', 'e0p', 'e0p_def'})));
assert(all(ismember(req, hd)), 'every column dg_eval.py requires is in the header');
assert(all(cell2mat(T(2:end, strcmp(hd, 'exists'))) == 0));
assert(all(isnan(cell2mat(T(2:end, strcmp(hd, 'vel_fused'))))), 'no file: vel_fused NaN');

%% 2 two real tiny flights read back
od = fullfile(tdir, 'b');
copyfile(cleandir, od);
T = s5_check(tag, od, '', '', ex);
hd = T(1, :);
assert(all(ismember(req, hd)));
assert(size(T, 1) == 3);
cv = @(name, k) T{k + 1, strcmp(hd, name)};
assert(strcmp(cv('flyer', 1), 'e2cm2') && strcmp(cv('flyer', 2), 'e0p'));
assert(cv('readable', 1) == 1 && cv('readable', 2) == 1);
assert(cv('vel_fused', 1) == 1 && cv('vel_fused', 2) == 0, 'fc.vel: e2cm2 fuses the GNSS velocity, e0p does not');
assert(isnan(cv('v_first', 1)) && isnan(cv('v_first', 2)), 'v_first is not logged: NaN');
for k = 1:2
    assert(isfinite(cv('law_present', k)) && (cv('law_present', k) == 0 || cv('law_present', k) == 1));
end
if cv('entered', 1) == 1
    assert(cv('law_present', 1) == 1 && cv('law_sig', 1) > 0 && cv('law_T', 1) > 0 && cv('law_q', 1) >= 0 && cv('n_law_app', 1) >= 1);
    assert(isfinite(cv('c3a_err', 1)) && isfinite(cv('c3_move', 1)));
end
assert(cv('law_present', 2) == 0, 'e0p has no E2 law');
fid = fopen(fullfile(od, [tag '_features.csv']));
assert(fid > 0);
fclose(fid);

%% 3 a clean non-entry still has the law fields
od = fullfile(tdir, 'c');
copyfile(cleandir, od);
f = fullfile(od, sprintf('%s_e2cm2_%d.mat', tag, seed));
Z = load(f);
r = Z.r;
r.entered = false;
r.regained = true;
r.out = false;
r.env.e2law = [];
r.env.n_law = [];
r.env.em_entry = [];
r.env.e1cal = [];
save(f, 'r', '-v7');
T = s5_check(tag, od, '', '', ex);
hd = T(1, :);
cv = @(name, k) T{k + 1, strcmp(hd, name)};
assert(cv('entered', 1) == 0 && strcmp(cv('nonentry_class', 1), 'regained_not_entered'));
assert(cv('law_present', 1) == 0 && cv('vel_fused', 1) == 1, 'a non-entry: law_present is written (0), vel_fused kept');
assert(isnan(cv('law_sig', 1)) && isnan(cv('n_law_app', 1)) && isnan(cv('c3a_err', 1)));

%% 4 a missing file
od = fullfile(tdir, 'd');
copyfile(cleandir, od);
delete(fullfile(od, sprintf('%s_e0p_%d.mat', tag, seed)));
T = s5_check(tag, od, '', '', ex);
hd = T(1, :);
cv = @(name, k) T{k + 1, strcmp(hd, name)};
assert(cv('exists', 2) == 0 && isnan(cv('vel_fused', 2)) && cv('exists', 1) == 1 && cv('vel_fused', 1) == 1);
