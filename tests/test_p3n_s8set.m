% TEST_P3N_S8SET The guarded loader of the S8 test wind (S78_criteria.md Section 20 item 4), on a SYNTHETIC set in a temp folder. No test-day wind is read, nothing is flown.
%   1  without RELEASED the set is refused before any file is opened (the table may even be missing)
%   2  with RELEASED: the table is read, the class file and the row inside it are right, the row is marked released and P3N_WIND_SEG returns exactly the file's wind
%   3  the two kinds never mix: a calibration row in the S8 table, the S8 table read as calibration, a calibration table read as test, an unknown kind are all refused
%   4  P3N_WIND_SEG refuses a test row without the mark; calibration rows never get the mark (old sets: the row is the table row, unchanged)
%   5  S8_SEEDS refuses on the repository itself (data/s8/RELEASED is absent)
% Every section runs alone (L14, L22, L26).
root = add_project_paths();
for d = {'wpr', 'wpn', 'p3d'}
    addpath(fullfile(root, 'experiments', d{1}));
end
p = params_default();
c = sk8_px4_params(p);
pw = wpn_sk8px4(p, wpr_params(p), c, 'WORST');
p3 = p3_sk8px4(p3_params(pw), c);
n3 = p3n_params(pw, p3);
tr = tempname();                                   % a synthetic repository root: data/s8 only
d8 = fullfile(tr, 'data', 's8');
mkdir(d8);
cls = {'light', 'moderate', 'strong'};
hdr = 'seed,row,class,vib,source,day,seg,start_sample,u_mean_20m,sigma_u,split';
row = '%d,%d,%s,vrlo,wfip2_z21_son21m,20160101,%d,0,5.0,1.0,%s\n';
fid = fopen(fullfile(d8, 's8_segments.csv'), 'w');
fprintf(fid, '%s\n', hdr);
for k = 1:3
    segs_cms = zeros(2, 3, 600, 'int16');
    for i = 1:2
        segs_cms(i, :, :) = int16(1000*k + 100*i + repmat((1:3).', 1, 600) + repmat(mod(1:600, 7), 3, 1));
        fprintf(fid, row, 93200 + 2*(k - 1) + i, 2*(k - 1) + i, cls{k}, i, 'test');
    end
    fs = 20;
    save(fullfile(d8, sprintf('s8_wind_%s.mat', cls{k})), 'segs_cms', 'fs', '-v7');
end
fclose(fid);
rel = fullfile(d8, 'RELEASED');

%% 1 refused without the release
if exist(rel, 'file')
    delete(rel);
end
id = 'none';
try
    p3n_seg_set('s8', tr);
catch err
    id = err.identifier;
end
assert(strcmp(id, 'p3n_seg_set:not_released'), id);
id = 'none';
try
    p3n_seg_set('s8', tempname());                 % no table at all: still refused for the release, so nothing was opened
catch err
    id = err.identifier;
end
assert(strcmp(id, 'p3n_seg_set:not_released'), id);

%% 2 released: row, mark, wind
fid = fopen(rel, 'w');
fclose(fid);
S = p3n_seg_set('s8', tr);
assert(numel(S.tab) == 6 && isequal([S.tab.seed], 93201:93206) && ~isfield(S.tab, 'released'));
cache = struct();
for sd = 93201:93206
    [sr, Bk, cache] = p3n_seg_pick(S, sd, cache);
    k = ceil((sd - 93200)/2);
    i = sd - 93200 - 2*(k - 1);
    assert(strcmp(sr.class, cls{k}) && sr.row == i && isequal(sr.released, true));
    W = p3n_wind_seg(Bk, sr, 20, p3, n3);
    F = load(fullfile(d8, sprintf('s8_wind_%s.mat', cls{k})));
    ref = double(squeeze(F.segs_cms(i, 1:2, 1:400)))/n3.wind.cm_per_m;
    assert(isequal(W.wh(:, 1:400), ref) && strcmp(W.vert, 'measured'));
end
id = 'none';
try
    p3n_seg_pick(S, 94001, struct());
catch err
    id = err.identifier;
end
assert(strcmp(id, 'p3n_seg_pick:seed'), id);
delete(rel);

%% 3 the kinds never mix
f8 = fullfile(d8, 's8_segments.csv');
f7 = fullfile(root, 'data', 's7', 's7_segments.csv');
dm = tempname();
mkdir(dm);
fmix = fullfile(dm, 's8_segments.csv');
fid = fopen(fmix, 'w');
fprintf(fid, '%s\n', hdr);
fprintf(fid, row, 93201, 1, 'light', 1, 'test');
fprintf(fid, row, 93202, 2, 'light', 2, 'calibration/dev');
fclose(fid);
want = {{f8}, 'p3n_seg_table:kind'; {f8, 'calibration'}, 'p3n_seg_table:kind'; {f7, 'test'}, 'p3n_seg_table:kind'; {f7, 'all'}, 'p3n_seg_table:kind'; {fmix, 'test'}, 'p3n_seg_table:split'};
for i = 1:size(want, 1)
    id = 'none';
    ar = want{i, 1};
    try
        p3n_seg_table(ar{:});
    catch err
        id = err.identifier;
    end
    assert(strcmp(id, want{i, 2}), 'case %d: %s', i, id);
end
assert(numel(p3n_seg_table(f8, 'test')) == 6);

%% 4 the mark
Bk = load(fullfile(d8, 's8_wind_light.mat'));
T = p3n_seg_table(fullfile(d8, 's8_segments.csv'), 'test');
sr = T(1);
bad = {sr, setfield(sr, 'released', false), setfield(setfield(sr, 'released', true), 'split', 'unused')}; %#ok<SFLD>
for i = 1:numel(bad)
    id = 'none';
    try
        p3n_wind_seg(Bk, bad{i}, 20, p3, n3);
    catch err
        id = err.identifier;
    end
    assert(strcmp(id, 'p3n_wind_seg:split'), 'case %d: %s', i, id);
end
S7 = p3n_seg_set('s7', root);
r7 = p3n_seg_pick(S7, 94001, struct());
assert(~isfield(r7, 'released'), 'a calibration row is never marked');

%% 5 the repository itself is not released
assert(exist(fullfile(root, 'data', 's8', 'RELEASED'), 'file') ~= 2, 'this test needs data/s8/RELEASED to be absent');
id = 'none';
try
    s8_seeds();
catch err
    id = err.identifier;
end
assert(strcmp(id, 'p3n_seg_set:not_released'), id);
disp('test_p3n_s8set: ALL PASS');
