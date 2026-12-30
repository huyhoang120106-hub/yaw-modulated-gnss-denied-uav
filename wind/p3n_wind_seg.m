function W = p3n_wind_seg(Bk, sr, T_need, p3, n3)
%P3N_WIND_SEG One measured wind segment in 3D, 1:1 in time (stage S5, item W; S5_design.md Section 2).
%   W = P3N_WIND_SEG(Bk, sr, T_need, p3, n3): n3 = P3N_PARAMS (n3.wind.cm_per_m, n3.wind.n_hold); Bk = load('data/s3_wind.mat') (segs_cms int16 cm/s, rows x 3 x samples,
%   components north / east / down toward, fs), sr = one row of P3N_SEG_TABLE, T_need = seconds of wind the flight
%   reads, p3 = P3_PARAMS struct (p3.wind.sigma_w / sigma_u = the MIL ratio).
%     W.wh      2 x N horizontal wind toward N, E [m/s]  (N = round(T_need fs) + 2: the last sample is held for the
%               2 samples the interpolation reads past the end, as 2D WPN_SIMULATE opt.wind_seg)
%     W.fs      sample rate [Hz]
%     W.src     the table row's source
%     W.vert    'measured' (ASIT, WFIP2) or 'dryden' (MoTUS: the bank's vertical is not used)
%     W.wz      1 x N measured vertical (down, toward) minus its mean over the WHOLE segment (P3_MISSION:57-59), sliced to N [m/s]; [] for 'dryden'
%     W.sigma_w vertical gust sigma for the Dryden vertical = sr.sigma_u x MIL ratio (P3_MISSION: wd.sigma_w)
%   Errors p3n_wind_seg:short if the segment is shorter than T_need, p3n_wind_seg:split if sr is neither calibration
%   nor a test row marked released by P3N_SEG_PICK (S8 only).
%   Reads no truth. The vertical Dryden itself is stepped by the caller (dryden3_disc).
assert(strncmp(sr.split, 'calibration', numel('calibration')) || ...
    (strncmp(sr.split, 'test', numel('test')) && isfield(sr, 'released') && isequal(sr.released, true)), 'p3n_wind_seg:split', ...
    'segment %d: split "%s" is not calibration (nor a released test row)', sr.row, sr.split);
fs = double(Bk.fs);
cm_per_m = n3.wind.cm_per_m;
n_hold = n3.wind.n_hold;
nseg = round(T_need*fs) + n_hold;
nav = size(Bk.segs_cms, 3);
assert(nav >= nseg - n_hold, 'p3n_wind_seg:short', ...
    'the segment is shorter than the request (%d < %d samples)', nav, nseg - n_hold);
full = double(squeeze(Bk.segs_cms(sr.row, :, :)))/cm_per_m;      % 3 x all samples of the segment
nuse = min(nav, nseg);
raw = full(:, 1:nuse);
raw = [raw, repmat(raw(:, end), 1, nseg - nuse)];
W.wh = raw(1:2, :);
W.fs = fs;
W.src = sr.source;
if strcmp(sr.source, 'motus')
    W.vert = 'dryden';
    W.wz = [];
else
    W.vert = 'measured';
    wzf = full(3, :) - mean(full(3, :));          % mean over the whole segment, not the window
    W.wz = [wzf(1:nuse), repmat(wzf(nuse), 1, nseg - nuse)];
end
W.sigma_w = sr.sigma_u*p3.wind.sigma_w/p3.wind.sigma_u;
end
