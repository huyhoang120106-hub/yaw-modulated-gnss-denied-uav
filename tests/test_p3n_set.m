% TEST_P3N_SET Ticket T3 (stage S7 prerequisites): the wind-bank sets of P3N_RUN (P3N_SEG_SET, P3N_SEG_PICK, config/p3n_sets).
% Nothing is flown; the S7 rows are only read (one segment is cut by P3N_WIND_SEG). The failing-run checks use dev seeds 92801-92850
% (no segment) only as "seed absent" cases. No S8 file exists or is read.
root = add_project_paths();
for d = {'wpr', 'wpn', 'p3d'}
    addpath(fullfile(root, 'experiments', d{1}));
end
sets = p3n_sets();
% shared by several sections: MATLAB runs each %% section of a script test in its own workspace (L22, L26)
S7 = p3n_seg_set('s7', root);
od = fullfile(tempname(), 'env');

%% 1 s3 unchanged: the picked row and wind equal the old loader (2 seeds)
S3 = p3n_seg_set('s3', root);
old = p3n_seg_table(fullfile(root, 'data', 's3_segments.csv'));
Bold = load(fullfile(root, 'data', 's3_wind.mat'));
assert(isequal(S3.tab, old));
cache = struct();
for sd = [92651 92777]
    [sr, Bk, cache] = p3n_seg_pick(S3, sd, cache);
    assert(isequal(sr, old([old.seed] == sd)));
    assert(isequal(Bk, Bold));
end
assert(strcmp(S3.cfg.guards{1}, 's3_qc.csv') && numel(S3.cfg.guards) == 1);

%% 2 s7: 600 rows, class file picked from the row, row index inside the file, wind equal to the file
assert(numel(S7.tab) == 600 && isequal([S7.tab.seed], 94001:94600) && isequal([S7.tab.row], 1:600));
assert(all(strncmp({S7.tab.split}, 'calibration', 11)));
cache = struct();
cls = {'light', 'moderate', 'strong'};
for k = 1:3
    sd0 = 94000 + 200*(k - 1);
    for sd = [sd0 + 1, sd0 + 200]
        [sr, Bk, cache] = p3n_seg_pick(S7, sd, cache);
        assert(strcmp(sr.class, cls{k}), 'class of seed %d', sd);
        assert(isequal(size(Bk.segs_cms), [200 3 32000]) && isa(Bk.segs_cms, 'int16'));
        assert(sr.row == 1 + 199*(sd == sd0 + 200), 'row inside the class file');
        Bf = load(fullfile(root, 'data', 's7', sprintf('s7_wind_%s.mat', cls{k})));
        assert(isequal(Bk.segs_cms, Bf.segs_cms) && Bk.fs == Bf.fs);
        assert(S7.tab(sd - 94000).row - 200*(k - 1) == sr.row);
    end
end
assert(all(isfield(cache, cls)));
p = params_default();
c = sk8_px4_params(p);
pw = wpn_sk8px4(p, wpr_params(p), c, 'WORST');
p3 = p3_sk8px4(p3_params(pw), c);
n3 = p3n_params(pw, p3);
[sr, Bk] = p3n_seg_pick(S7, 94250, struct());                  % a moderate row: cut 20 s of wind through the S5 reader
W = p3n_wind_seg(Bk, sr, 20, p3, n3);
ref = double(squeeze(Bk.segs_cms(sr.row, 1:2, 1:round(20*double(Bk.fs)))))/n3.wind.cm_per_m;
assert(max(max(abs(W.wh(:, 1:size(ref, 2)) - ref))) == 0);

%% 3 s8 refused without data/s8/RELEASED, before any file is read; unknown set refused
assert(exist(fullfile(root, 'data', 's8', 'RELEASED'), 'file') ~= 2, 'this test needs data/s8/RELEASED to be absent');
assert(strcmp(sets.s8.release, 'RELEASED'));
try
    p3n_seg_set('s8', root);
    error('no error');
catch err
    assert(strcmp(err.identifier, 'p3n_seg_set:not_released'), ['id=' err.identifier]);
end
try
    p3n_run(1, 1, 'zz', 93201, struct('set', 's8', 'outdir', od));
    error('no error');
catch err
    assert(strcmp(err.identifier, 'p3n_seg_set:not_released'), ['id=' err.identifier]);
end
try
    p3n_seg_set('s9', root);
    error('no error');
catch err
    assert(strcmp(err.identifier, 'p3n_seg_set:unknown'), ['id=' err.identifier]);
end

%% 4 wrong-set seeds refused (before any flight, no file written)
cases = {'s7', 92651; 's7', 93201; 's7', 94601; 's7', 94000; 's3', 94001; 's3', 92801};
for i = 1:size(cases, 1)
    try
        p3n_run(1, 1, 'zz', cases{i, 2}, struct('set', cases{i, 1}, 'flyers', {{'e2cm'}}, 'outdir', od));
        error('no error');
    catch err
        assert(strcmp(err.identifier, 'p3n_run:seed'), '%s %d: %s', cases{i, 1}, cases{i, 2}, ['id=' err.identifier]);
    end
end
try
    p3n_seg_pick(S7, 92651, struct());
    error('no error');
catch err
    assert(strcmp(err.identifier, 'p3n_seg_pick:seed'), ['id=' err.identifier]);
end
assert(isempty(dir(fullfile(od, '*.mat'))));
disp('test_p3n_set: pass');
