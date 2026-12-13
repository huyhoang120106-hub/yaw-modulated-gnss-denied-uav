% TEST_P3N_WIND Stage S5, ticket T-W: the segment wind in 3D (P3N_SEG_TABLE, P3N_WIND_SEG, P3N_WIND_AT).
% Seeds for the random times: dev block 92801-92850 (S5 unit and mechanics checks only), not a segment seed.
root = add_project_paths();
for d = {'wpr', 'wpn', 'p3d'}
    addpath(fullfile(root, 'experiments', d{1}));
end
p = params_default();
c = sk8_px4_params(p);
pw = wpn_sk8px4(p, wpr_params(p), c, 'WORST');
p3 = p3_sk8px4(p3_params(pw), c);
n3 = p3n_params(pw, p3);

%% 1 table: 150 rows, sources, split, seeds in order
tab = p3n_seg_table(fullfile(root, 'data', 's3_segments.csv'));
src = {tab.source};
assert(numel(tab) == 150);
assert(sum(strcmp(src, 'asit')) == 58);
assert(sum(strcmp(src, 'motus')) == 33);
assert(sum(strcmp(src, 'wfip2_z21_son21m')) == 59);
assert(all(strcmp({tab.split}, 'calibration/dev')));
assert(isequal([tab.seed], 92651:92800));
fn = fieldnames(tab);
assert(isequal(fn(:).', {'seed', 'row', 'class', 'vib', 'source', 'day', 'seg', 'start_sample', 'u_mean_20m', 'sigma_u', 'split'}));

%% 2 horizontal wind equals the 2D interpolation rule (rows 1, 60, 150; 100 random times in [0, 1500] s)
tab = p3n_seg_table(fullfile(root, 'data', 's3_segments.csv'));
Bk = load(fullfile(root, 'data', 's3_wind.mat'));
Tneed = 1500;
fs = double(Bk.fs);
rs = rand_stream(92801);
tt_all = Tneed*stream_rand(rs, 1, 100);
for row = [1 60 150]
    W = p3n_wind_seg(Bk, tab(row), Tneed, p3, n3);
    wd = double(squeeze(Bk.segs_cms(tab(row).row, 1:2, :)))/100;
    w = p3n_wind_at(W, tt_all);
    tt = tt_all*fs;
    i0 = floor(tt);
    fr = tt - i0;
    ref = wd(:, i0 + 1).*(1 - fr) + wd(:, i0 + 2).*fr;
    assert(size(w, 2) == 100);
    assert(max(max(abs(w(1:2, :) - ref))) <= 1e-12);
end

%% 3 vertical: MoTUS by Dryden (sigma_w by the MIL ratio), ASIT measured with zero mean
tab = p3n_seg_table(fullfile(root, 'data', 's3_segments.csv'));
Bk = load(fullfile(root, 'data', 's3_wind.mat'));
Tneed = 1500;
im = find(strcmp({tab.source}, 'motus'), 1);
ia = find(strcmp({tab.source}, 'asit'), 1);
Wm = p3n_wind_seg(Bk, tab(im), Tneed, p3, n3);
assert(strcmp(Wm.vert, 'dryden'));
assert(isempty(Wm.wz));
assert(abs(Wm.sigma_w - tab(im).sigma_u*p3.wind.sigma_w/p3.wind.sigma_u) <= 1e-12);
Wa = p3n_wind_seg(Bk, tab(ia), Tneed, p3, n3);
assert(strcmp(Wa.vert, 'measured'));
assert(numel(Wa.wz) == size(Wa.wh, 2));
% the mean is removed over the WHOLE segment (p3_mission.m:57-59), then the flight window is sliced
full = double(squeeze(Bk.segs_cms(tab(ia).row, 3, :)))/100;
full = (full - mean(full)).';
assert(abs(mean(full)) <= 1e-12);
nw = round(Tneed*double(Bk.fs)) + 2;
assert(max(abs(Wa.wz(1:nw) - full(1:nw))) <= 1e-12);

%% 4 a request longer than the segment raises p3n_wind_seg:short
tab = p3n_seg_table(fullfile(root, 'data', 's3_segments.csv'));
Bk = load(fullfile(root, 'data', 's3_wind.mat'));
Tlong = 2*size(Bk.segs_cms, 3)/double(Bk.fs);
err = '';
try
    p3n_wind_seg(Bk, tab(1), Tlong, p3, n3);
catch e
    err = e.identifier;
end
assert(strcmp(err, 'p3n_wind_seg:short'));

%% 5 W-a vertical row of P3N_WIND_AT: ASIT = interpolated (bank row 3 / cm_per_m minus the whole-segment mean); MoTUS = 0
tab = p3n_seg_table(fullfile(root, 'data', 's3_segments.csv'));
Bk = load(fullfile(root, 'data', 's3_wind.mat'));
Tneed = 1500;
fs = double(Bk.fs);
rs = rand_stream(92809);
tt_all = Tneed*stream_rand(rs, 1, 100);
tt = tt_all*fs;
i0 = floor(tt);
fr = tt - i0;
ia = [find(strcmp({tab.source}, 'asit'), 1), find(strcmp({tab.source}, 'wfip2_z21_son21m'), 1)];
for row = ia
    W = p3n_wind_seg(Bk, tab(row), Tneed, p3, n3);
    zf = double(squeeze(Bk.segs_cms(tab(row).row, 3, :))).'/n3.wind.cm_per_m;
    zf = zf - mean(zf);
    ref = zf(i0 + 1).*(1 - fr) + zf(i0 + 2).*fr;
    w = p3n_wind_at(W, tt_all);
    assert(max(abs(w(3, :) - ref)) <= 1e-12, 'row 3 differs from the interpolation (segment %d)', row);
    assert(max(abs(ref)) > 0.01, 'the vertical reference is not informative');
end
for row = find(strcmp({tab.source}, 'motus'), 1)
    W = p3n_wind_seg(Bk, tab(row), Tneed, p3, n3);
    w = p3n_wind_at(W, tt_all);
    assert(isequal(w(3, :), zeros(1, 100)), 'MoTUS row 3 must be exactly 0');
end

%% 6 W-b T_need = the full segment: N = 32002, last sample in all 3 rows, one more sample errors p3n_wind_seg:short
tab = p3n_seg_table(fullfile(root, 'data', 's3_segments.csv'));
Bk = load(fullfile(root, 'data', 's3_wind.mat'));
fs = double(Bk.fs);
T_need = size(Bk.segs_cms, 3)/fs;
for row = [find(strcmp({tab.source}, 'asit'), 1), find(strcmp({tab.source}, 'motus'), 1)]
    W = p3n_wind_seg(Bk, tab(row), T_need, p3, n3);
    assert(size(Bk.segs_cms, 3) == 32000 && size(W.wh, 2) == 32002, 'N = %d', size(W.wh, 2));
    full = double(squeeze(Bk.segs_cms(tab(row).row, :, :)))/n3.wind.cm_per_m;
    last = full(:, end);
    if strcmp(tab(row).source, 'motus')
        last(3) = 0;
    else
        last(3) = last(3) - mean(full(3, :));
    end
    w = p3n_wind_at(W, T_need);
    assert(max(abs(w - last)) <= 1e-12, 'last sample, segment %d', row);
    % the hold region: both held samples equal the last
    assert(max(max(abs(W.wh(:, end - 1:end) - last(1:2)))) <= 1e-12);
    if ~isempty(W.wz)
        assert(max(abs(W.wz(end - 1:end) - last(3))) <= 1e-12);
    end
    err = '';
    try
        p3n_wind_seg(Bk, tab(row), T_need + 1/fs, p3, n3);
    catch e
        err = e.identifier;
    end
    assert(strcmp(err, 'p3n_wind_seg:short'), 'T_need + 1/fs: got "%s"', err);
end

%% 7 W-c the split guards: p3n_wind_seg:split and p3n_seg_table:split
tab = p3n_seg_table(fullfile(root, 'data', 's3_segments.csv'));
Bk = load(fullfile(root, 'data', 's3_wind.mat'));
sr = tab(1);
sr.split = 'test';
err = '';
try
    p3n_wind_seg(Bk, sr, 100, p3, n3);
catch e
    err = e.identifier;
end
assert(strcmp(err, 'p3n_wind_seg:split'), 'wind_seg split guard: got "%s"', err);
lines = strsplit(strrep(fileread(fullfile(root, 'data', 's3_segments.csv')), char(13), ''), char(10));
lines = lines(~cellfun(@isempty, lines));
assert(numel(lines) == 151);
li = 40;
assert(~isempty(regexp(lines{li}, 'calibration/dev$', 'once')), 'row text: %s', lines{li});
lines{li} = regexprep(lines{li}, 'calibration/dev$', 'test');
fn = [tempname() '.csv'];
fid = fopen(fn, 'w');
fprintf(fid, '%s\n', lines{:});
fclose(fid);
err = '';
try
    p3n_seg_table(fn);
catch e
    err = e.identifier;
end
delete(fn);
assert(strcmp(err, 'p3n_seg_table:split'), 'seg_table split guard: got "%s"', err);

%% 8 the header guard: p3n_seg_table:header (a temp CSV with two columns swapped must error)
lines = strsplit(strrep(fileread(fullfile(root, 'data', 's3_segments.csv')), char(13), ''), char(10));
lines = lines(~cellfun(@isempty, lines));
lines{1} = strrep(lines{1}, 'class,vib', 'vib,class');
assert(strcmp(lines{1}, 'seed,row,vib,class,source,day,seg,start_sample,u_mean_20m,sigma_u,split'));
fn = [tempname() '.csv'];
fid = fopen(fn, 'w');
fprintf(fid, '%s\n', lines{:});
fclose(fid);
err = '';
try
    p3n_seg_table(fn);
catch e
    err = e.identifier;
end
delete(fn);
assert(strcmp(err, 'p3n_seg_table:header'), 'seg_table header guard: got "%s"', err);
disp('test_p3n_wind: header guard ok');
