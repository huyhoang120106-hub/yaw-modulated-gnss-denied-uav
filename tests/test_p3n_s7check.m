% TEST_P3N_S7CHECK Stage S7 ticket: CHECKS/S5_CHECK with tag 's7' (the 600 calibration seeds of data/s7/s7_segments.csv x 10 flyers = 6000 flights),
% S7_SEEDS, the 'seeds': 's7' key of .github/workflows/sim.yml, the export of the s7 table, the refusal of tag s8.
%   1  S7_SEEDS = the seed column of the csv (read here with textscan, not typed), 600 values, all in 94001-94600; the tag names 6000 flights in the ticket's order
%      (seed-major, flyers in the ticket's order), the header equals tag dg2's header (same columns, v3_flag and v3_Tw last), nothing exists, v3_flag NaN
%   2  purpose 'S7 tag smoke': ONE s7 seed (94001) and ONE flyer (e2cm3), a short mission (TEST ONLY values), flown by P3N_RUN with set 's7'; s5_check('s7') on a
%      folder holding only that file (a job's slice) reads it (exists 1, 599 x 10 + 9 rows without a file), writes s7_flights.csv and s7_features.csv, the
%      set 's7' reached the flight (r.seg_row = the csv row of the seed), the features table (when the flight entered) names the seed and the csv's class
%   3  the old tags are unchanged: s6 has no v3 columns; dg2 and s7 have the same header; dg2 names 704 flights, s6 600 flights; p3n_export without a segset is the s3 export
%   4  the guard of sim.yml: seeds "s7" gives s7_seeds() in the p3n command and needs set s7 (a request with another set is refused); the request lists no seed
%   5  the s8 tag refuses (p3n_seg_set:not_released) while data/s8/RELEASED is absent, before any file is read or written; also when the test's ex names seeds or flyers
%   6  the second export of tag s8 (corridor widths 10, 30, 40), on the flown s7 file: its header, and L10 <= L30 <= L40
% Seed: 94001 (calibration, mechanics only; no result is read for any claim). No flight on GitHub, no 93xxx seed, no S8 data.
% Every %% section runs alone under runtests (bug L14, L22, L26): shared variables are in the preamble; no chained indexing of a cell literal (L29).
root = add_project_paths();
for d = {'wpr', 'wpn', 'p3d', 'p2'}
    addpath(fullfile(root, 'experiments', d{1}));
end
addpath(fullfile(root, 'checks'));
tag = 's7';
fl7 = {'e2cm3', 'e0cm3', 'iaer2', 'iaert2', 'iaer1002', 'iaert1002', 'vb2', 'vbt2', 'e0p', 'e0p_def'};
fid = fopen(fullfile(root, 'data', 's7', 's7_segments.csv'), 'r');
txt = fread(fid, Inf, '*char').';
fclose(fid);
q = textscan(txt, '%f %*[^\n]', 'Delimiter', ',', 'HeaderLines', 1);
csv_seeds = q{1}(:).';
tdir = tempname();
mkdir(tdir);
od1 = fullfile(tdir, 'a');
mkdir(od1);
T1 = s5_check(tag, od1);
hd1 = T1(1, :);
seed = 94001;
od2 = fullfile(tdir, 'b');
mkdir(od2);
sim = struct('T_draw', 230, 't_loss', 110.013, 'cal_sweep', 0, 'pre_fig8', false, 'traj', struct('t_start', 2, 't_stop', 6), ...   % TEST ONLY: short mission
    'mis', struct('Tfwd', 5, 'loops', [1 1], 'horizon', 10, 'back', 10, 'cal_tail', 2, 'f8_amp', 2));
p3n_run(1, 1, tag, seed, struct('flyers', {{'e2cm3'}}, 'outdir', od2, 'split', 'pair', 'set', 's7', 'sim', sim));
T2 = s5_check(tag, od2);
hd2 = T2(1, :);

%% 1 the expected set of the tag
assert(numel(csv_seeds) == 600 && all(csv_seeds >= 94001 & csv_seeds <= 94600) && numel(unique(csv_seeds)) == 600);
assert(isequal(s7_seeds(), csv_seeds), 's7_seeds is the csv column');
assert(size(T1, 1) == 6001, '600 seeds x 10 flyers = 6000 rows');
sd = cell2mat(T1(2:end, strcmp(hd1, 'seed'))).';
assert(isequal(sd, reshape(repmat(csv_seeds, 10, 1), 1, [])), 'seed-major in the csv order');
fl = T1(2:end, strcmp(hd1, 'flyer'));
assert(isequal(fl(1:10).', fl7), 'the ticket order');
assert(isequal(fl(end - 9:end).', fl7));
assert(~any(strcmp(fl, 'e2cm2')), 'e2cm2 is not a flyer of s7');
assert(all(strcmp(T1(2:end, strcmp(hd1, 'tag')), 's7')));
assert(all(cell2mat(T1(2:end, strcmp(hd1, 'exists'))) == 0));
assert(all(isnan(cell2mat(T1(2:end, strcmp(hd1, 'v3_flag'))))), 'no file: v3_flag NaN');
assert(isequal(hd1(end - 1:end), {'v3_flag', 'v3_Tw'}));
Td1 = s5_check('dg2', fullfile(tdir, 'a'));
assert(isequal(hd1, Td1(1, :)), 'the header of s7 is the header of dg2');

%% 2 the smoke: one seed, one flyer, set s7 through P3N_RUN, a job's slice
hd = hd2;
assert(isequal(hd, hd1));
ex = cell2mat(T2(2:end, strcmp(hd, 'exists')));
assert(sum(ex) == 1 && numel(ex) == 6000, 'only the one flown file exists');
k = find(ex == 1);
assert(k == 1, 'seed 94001, e2cm3 is the first expected flight');
assert(cell2mat(T2(2, strcmp(hd, 'readable'))) == 1);
assert(cell2mat(T2(2, strcmp(hd, 'v3_flag'))) == 1, 'e2cm3 has the v3 branch');
assert(isnan(cell2mat(T2(3, strcmp(hd, 'v3_flag')))), 'a flight without a file: NaN');
Z = load(fullfile(od2, 's7_e2cm3_94001.mat'));
assert(Z.r.seg_row == 1, 'set s7 reached the flight: the row of seed 94001 in s7_segments.csv');
assert(exist(fullfile(od2, 's7_flights.csv'), 'file') == 2 && exist(fullfile(od2, 's7_features.csv'), 'file') == 2);
ft = strsplit(strtrim(fileread(fullfile(od2, 's7_features.csv'))), char(10));
fh = strsplit(ft{1}, ',');
assert(strcmp(fh{end - 1}, 'wh_n') && strcmp(fh{end}, 'wh_e') && strcmp(fh{end - 2}, 'cal_ok'));
fprintf('test_p3n_s7check 2: entered %d, feature rows %d\n', cell2mat(T2(2, strcmp(hd, 'entered'))), numel(ft) - 1);
if cell2mat(T2(2, strcmp(hd, 'entered'))) == 1 && numel(ft) > 1
    c1 = strsplit(ft{2}, ',');
    assert(strcmp(c1{1}, '94001') && strcmp(c1{2}, 'e2cm3') && strcmp(c1{3}, 'light') && strcmp(c1{4}, 'vrlo'), 'seed, flyer, class, vib of the s7 table');
end
% p3n_export with a segset reads the s7 table; without one the s3 table
assert(p3n_export(od2, fullfile(tdir, 'f7.csv'), [20 50], 's7', 'entry', {'e2cm3'}, true, 's7') == double(cell2mat(T2(2, strcmp(hd, 'entered'))) == 1 && numel(ft) > 1));
assert(p3n_export(od2, fullfile(tdir, 'f3.csv'), [20 50], 's7', 'entry', {'e2cm3'}, true) == 0, 'the s3 table has no seed 94001');

%% 3 the old tags are unchanged
Td = s5_check('dg2', fullfile(tdir, 'a'));
T6 = s5_check('s6', fullfile(tdir, 'a'));
assert(size(T6, 1) == 601 && ~any(strcmp(T6(1, :), 'v3_flag')) && ~any(strcmp(T6(1, :), 'wh_n')), 's6: 60 seeds x 10 flyers, no v3 columns');
assert(size(Td, 1) == 705 && isequal(unique(Td(2:end, strcmp(Td(1, :), 'tag'))), {'dg2'}), 'dg2: 704 flights');
Tf = s5_check('s5f', fullfile(tdir, 'a'));
assert(size(Tf, 1) == 25, 's5f: 3 seeds x 8 flyers');
assert(isequal(Tf(1, :), T6(1, :)), 'the old header of s5f and s6');

%% 4 the guard of sim.yml
yml = fileread(fullfile(root, '.github', 'workflows', 'sim.yml'));
assert(~isempty(strfind(yml, 'sd="s7_seeds()"')), 'sim.yml expands seeds "s7"');
assert(~isempty(regexp(yml, 's7\) \[ "\$\(q ''\.set // "s3"''\)" = s7 \]', 'once')), 'seeds "s7" needs set s7');
assert(~isempty(strfind(yml, 'sd="rn_pre_seeds()"')) && ~isempty(strfind(yml, 'addpath(fullfile(''experiments'', ''p3d''))')), 'rn_pre and the p3d path unchanged');

%% 5 tag s8 without the release
assert(exist(fullfile(root, 'data', 's8', 'RELEASED'), 'file') ~= 2, 'this test needs data/s8/RELEASED to be absent');
od8 = fullfile(tdir, 'e8');
mkdir(od8);
ex8 = struct('seeds', 93201, 'flyers', {{'e2cm5'}});
for k = 1:2
    id = 'none';
    try
        if k == 1
            s5_check('s8', od8);
        else
            s5_check('s8', od8, '', '', ex8);
        end
    catch err
        id = err.identifier;
    end
    assert(strcmp(id, 'p3n_seg_set:not_released'), 'id=%s', id);
end
assert(isempty(dir(fullfile(od8, '*.csv'))), 'a refused tag writes nothing');

%% 6 the second export of tag s8
ftol = fullfile(tdir, 'tol.csv');
ntol = p3n_export(od2, ftol, [10 30 40], 's7', 'entry', {'e2cm3'}, true, 's7');
tl = strsplit(strtrim(fileread(ftol)), char(10));
th = strsplit(tl{1}, ',');
for w = [10 30 40]
    assert(any(strcmp(th, sprintf('L%d', w))) && any(strcmp(th, sprintf('ds%d_1', w))) && any(strcmp(th, sprintf('dg%d_40', w))), 'columns of W %d', w);
end
assert(~any(strcmp(th, 'L20')) && ntol == numel(tl) - 1);
if ntol > 0
    v = strsplit(tl{2}, ',');
    L = cellfun(@str2double, v(ismember(th, {'L10', 'L30', 'L40'})));
    assert(numel(L) == 3 && issorted(L), 'a wider corridor is left later');
end
