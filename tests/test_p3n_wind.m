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
n3 = p3n_params(p, p3);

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
