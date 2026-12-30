% TEST_P3N_V5CHECK Lap V5 (V5_criteria.md Section 7): CHECKS/S5_CHECK with tag 'v5', V5_SEEDS, the flights table's strap_flag, the agreement with experiments/ml/v5_eval.py.
%   1  the tag 'v5' names the 695 expected flights (139 V5_SEEDS x 5 flyers in the ticket's order e2cm5 e0cm5 e2cm3 e0p_def e0p), seed-major; v5_seeds is the csv column of
%      analysis/staged/env/V5_dev_segments.csv (read here, not typed); the header holds every column v5_eval.py requires, and ends v3_flag, v3_Tw, strap_flag; nothing exists,
%      strap_flag NaN
%   2  a short real flight set (e2cm5 = E2 v5 strapdown base, e2cm3 = E2 v3; scripted short mission, TEST ONLY values): strap_flag 1 / 0, v3_flag 1 / 1, both readable;
%      the strapdown flag took effect in the flight (the logged error of e2cm5 differs from e2cm3's: the old code path would give the same numbers); the export has
%      wh_n, wh_e after cal_ok; the tilt_max column is finite
%   3  the old tags are unchanged: dg2 and dg have no strap_flag; dg2 keeps v3_flag, v3_Tw last; the v5 header is the dg2 header plus strap_flag
%   4  v5_eval.py and s5_check.m agree: the flyer order and the 139 seeds of the evaluator's constants are the ticket's (read from the file, not typed); the evaluator requires
%      exactly the columns this header writes
%   5  the guard of sim.yml for a v5 request: tag v5, set s3 (the default), seeds a list: p3n_run accepts the 139 seeds and refuses none (all QC-accepted, rule-H flyable)
% Seed: 92833 (dev block 92801-92850, mechanics only; the same short flights as test_p3n_dg2check). TEST ONLY values shorten the mission. No flight on GitHub, no seed 93xxx / 94xxx.
% Every %% section runs alone under runtests (bug L14, L22, L26): shared variables are set in the preamble, the flights are flown there once; no chained indexing of a cell
% literal (L11, L29).
root = add_project_paths();
for d = {'wpr', 'wpn', 'p3d', 'p2'}
    addpath(fullfile(root, 'experiments', d{1}));
end
addpath(fullfile(root, 'checks'));
tag = 'v5';
fl5 = {'e2cm5', 'e0cm5', 'e2cm3', 'e0p_def', 'e0p'};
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
seed = 92833;
fs2 = {'e2cm5', 'e2cm3'};
ex = struct('seeds', seed, 'flyers', {fs2});
tdir = tempname();
mkdir(tdir);
cleandir = fullfile(tdir, 'clean');
mkdir(cleandir);
rr = cell(1, 2);
for i = 1:2
    C0 = struct('p', pw, 'p3', p3, 'mp', mp, 'n3', n3, 'seg', [], 'cfg', cfg);
    R = p3n_mission(C0, seed, fs2{i});
    r = p3n_result(R, fs2{i});
    rr{i} = r;
    save(fullfile(cleandir, sprintf('%s_%s_%d.mat', tag, fs2{i}, seed)), 'r', '-v7');
end
od1 = fullfile(tdir, 'a');
mkdir(od1);
T1 = s5_check(tag, od1);
hd1 = T1(1, :);
% the segments csv, read with textscan (not typed)
fid = fopen(fullfile(root, 'analysis', 'staged', 'env', 'V5_dev_segments.csv'), 'r');
txt = fread(fid, Inf, '*char').';
fclose(fid);
q = textscan(txt, '%f %*[^\n]', 'Delimiter', ',', 'HeaderLines', 1);
csv_seeds = q{1}(:).';
% the evaluator's own constants, read from the file
ev = fileread(fullfile(root, 'experiments', 'ml', 'v5_eval.py'));
dgv = fileread(fullfile(root, 'experiments', 'ml', 'dg_eval.py'));

%% 1 the expected set of the tag
assert(numel(csv_seeds) == 139 && all(csv_seeds >= 92651 & csv_seeds <= 92800) && numel(unique(csv_seeds)) == 139);
assert(isequal(v5_seeds(), csv_seeds), 'v5_seeds is the csv column');
assert(size(T1, 1) == 696, '139 seeds x 5 flyers = 695 rows');
sd = cell2mat(T1(2:end, strcmp(hd1, 'seed'))).';
assert(isequal(sd, reshape(repmat(csv_seeds, 5, 1), 1, [])), 'seed-major in the csv order');
fl = T1(2:end, strcmp(hd1, 'flyer'));
assert(isequal(fl(1:5).', fl5), 'the ticket order');
assert(isequal(fl(end - 4:end).', fl5));
assert(~any(strcmp(fl, 'e0cm3')) && ~any(strcmp(fl, 'e2cm2')), 'e0cm3 and e2cm2 are not flyers of v5');
assert(all(strcmp(T1(2:end, strcmp(hd1, 'tag')), 'v5')));
assert(all(cell2mat(T1(2:end, strcmp(hd1, 'exists'))) == 0));
assert(all(isnan(cell2mat(T1(2:end, strcmp(hd1, 'strap_flag'))))) && all(isnan(cell2mat(T1(2:end, strcmp(hd1, 'v3_flag'))))), 'no file: the flags are NaN');
assert(isequal(hd1(end - 2:end), {'v3_flag', 'v3_Tw', 'strap_flag'}));
assert(any(strcmp(hd1, 'tilt_max')) && any(strcmp(hd1, 'vel_fused')) && any(strcmp(hd1, 'v_first')));

%% 2 two real short flights: strap_flag, v3_flag, the strapdown base took effect, the export columns
od = fullfile(tdir, 'b');
copyfile(cleandir, od);
T = s5_check(tag, od, '', '', ex);
hd = T(1, :);
assert(size(T, 1) == 3);
cv = @(name, k) T{k + 1, strcmp(hd, name)};
assert(strcmp(cv('flyer', 1), 'e2cm5') && strcmp(cv('flyer', 2), 'e2cm3') && cv('readable', 1) == 1 && cv('readable', 2) == 1);
assert(cv('strap_flag', 1) == 1 && cv('strap_flag', 2) == 0, 'strap_flag: e2cm5 has fc.strap, e2cm3 not');
assert(cv('v3_flag', 1) == 1 && cv('v3_flag', 2) == 1, 'both are v3-branch flyers');
fprintf('test_p3n_v5check 2: entered e2cm5 %d, e2cm3 %d, law_present %d / %d, tilt_max %g / %g\n', cv('entered', 1), cv('entered', 2), cv('law_present', 1), cv('law_present', 2), cv('tilt_max', 1), cv('tilt_max', 2));
assert(isfinite(cv('tilt_max', 1)) && isfinite(cv('tilt_max', 2)) && cv('tilt_max', 1) > 0, 'the true tilt is logged (the no-flip check M10 reads it)');
% the base took effect: the same seed, the same sensors, but the strapdown prediction: the logged estimation error differs from e2cm3's
e5 = rr{1}.env;
e3 = rr{2}.env;
assert(isfield(e5, 'ev') && isfield(e3, 'ev') && ~isempty(e5.ev) && ~isempty(e3.ev), 'both logs hold the error rows');
n = min(size(e5.ev, 2), size(e3.ev, 2));
assert(n >= 3, 'a few log samples');
assert(~isequaln(e5.ev(:, 1:n), e3.ev(:, 1:n)), 'e2cm5 flew the old code path: its log equals e2cm3''s');
fid = fopen(fullfile(od, [tag '_features.csv']));
hf = strsplit(strtrim(fgetl(fid)), ',');
fclose(fid);
assert(isequal(hf(end - 2:end), {'cal_ok', 'wh_n', 'wh_e'}), 'the export has wh_n, wh_e after cal_ok (as dg2)');

%% 3 the old tags are unchanged
od3 = fullfile(tdir, 'c');
mkdir(od3);
Tg = s5_check('dg2', od3);
hg = Tg(1, :);
assert(~any(strcmp(hg, 'strap_flag')) && isequal(hg(end - 1:end), {'v3_flag', 'v3_Tw'}), 'dg2 has no strap_flag');
assert(isequal(hd1(1:end - 1), hg), 'the v5 header is the dg2 header plus strap_flag');
od4 = fullfile(tdir, 'd');
mkdir(od4);
Td = s5_check('dg', od4);
assert(~any(strcmp(Td(1, :), 'strap_flag')) && ~any(strcmp(Td(1, :), 'v3_flag')), 'dg has neither');
assert(size(Tg, 1) == 705, 'dg2 still names 704 flights');

%% 4 the evaluator and the check agree
tk = regexp(ev, 'OURS, ABL, BASE3, REF, REF2 = ''([^'']+)'', ''([^'']+)'', ''([^'']+)'', ''([^'']+)'', ''([^'']+)''', 'tokens', 'once');
assert(~isempty(tk) && isequal(tk(:).', fl5), 'the evaluator names the flyers in the ticket order');
tks = regexp(ev, 'V5_SEEDS = \(([^)]*)\)', 'tokens', 'once');
assert(~isempty(tks));
evs = cellfun(@str2double, regexp(tks{1}, '\d{5}', 'match'));
assert(isequal(evs, csv_seeds), 'the evaluator''s V5_SEEDS are the csv column');
tk1 = regexp(dgv, 'REQ_FLIGHT_COLS = \(([^)]*)\)', 'tokens', 'once');
req = cellfun(@(x) x{1}, regexp(tk1{1}, '''([^'']+)''', 'tokens'), 'UniformOutput', false);
tk2 = regexp(ev, 'REQ_FLIGHT_COLS = D\.REQ_FLIGHT_COLS \+ \(([^)]*)\)', 'tokens', 'once');
assert(~isempty(tk2), 'the extra REQ_FLIGHT_COLS not found in v5_eval.py');
req = [req, cellfun(@(x) x{1}, regexp(tk2{1}, '''([^'']+)''', 'tokens'), 'UniformOutput', false)];
assert(all(ismember(req, hd1)), 'every column v5_eval.py requires is in the header');
assert(any(strcmp(req, 'strap_flag')) && any(strcmp(req, 'tilt_max')) && any(strcmp(req, 'v3_Tw')));

%% 5 the guard of sim.yml: the 139 seeds pass p3n_run's segment guards (set s3: the WQC file, column 4 = qc_ok)
S = p3n_seg_set('s3', root);
assert(strcmp(S.set, 's3') && all(csv_seeds >= S.cfg.seeds(1) & csv_seeds <= S.cfg.seeds(2)), 'the seeds are inside the s3 range');
assert(numel(S.cfg.guards) == 1 && strcmp(S.cfg.guards{1}, 's3_qc.csv'));
gf = fullfile(S.dir, S.cfg.guards{1});
assert(exist(gf, 'file') == 2, 'the guard file exists');
Q = textscan(fileread(gf), '%f %f %f %f', 'Delimiter', ',', 'HeaderLines', 1);
bad = intersect(csv_seeds, Q{1}(Q{4} == 0).');
assert(isempty(bad), 'a V5 seed fails the WQC guard: %s', mat2str(bad));
assert(sum(Q{4} == 0) == 7 && numel(Q{1}) == 150, 'the bank has 7 rejected segments of 150 (WQC.md)');
% p3n_pairs: 695 flights over the run request's jobs: every pair exactly once. With 40 jobs the stride of 40 is a multiple of the 5 flyers: every job would fly ONE flyer only
% (8 jobs of e2cm5, 8 of e0cm5, ...); with 39 jobs every job flies all five flyers (the stride 39 is 4 mod 5), so the slowest flyer is not concentrated
nj = 39;
total = 0;
seen = zeros(1, 0);
nk = zeros(1, nj);
for part = 1:nj
    pr = p3n_pairs(csv_seeds, fl5, part, nj, 'pair');
    total = total + numel(pr.seed);
    nk(part) = numel(unique(pr.flyer));
    for i = 1:numel(pr.seed)
        seen(end + 1) = pr.seed(i) * 10 + find(strcmp(fl5, pr.flyer{i})); %#ok<AGROW>
    end
end
assert(total == 695 && numel(unique(seen)) == 695, 'every (seed, flyer) pair is flown by exactly one of the 39 jobs');
assert(all(nk == 5), 'every job flies all five flyers (nparts 39)');
one = 0;
for part = 1:40
    pr = p3n_pairs(csv_seeds, fl5, part, 40, 'pair');
    one = one + (numel(unique(pr.flyer)) == 1);
end
assert(one == 40, 'with 40 jobs every job flies a single flyer (why the request uses 39)');
