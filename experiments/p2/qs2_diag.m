function out = qs2_diag(csvdir)
%QS2_DIAG Stage QS2 (analysis/staged/env/QS2_criteria.md): the truth-to-sample mapping by a lag scan against the
%   block-averaged truth wind (gate QS2-0), then QS's unchanged question (QS_DIAG with its own gate off).
%   out = QS2_DIAG(csvdir): csvdir as for QS_DIAG. The truth wind only scores the law, never enters a filter.
%   Run from the repo root after add_project_paths. Octave and MATLAB.
p = params_default();
w = wpr_params(p);
g = e1g_params(p, w);
Wd = load(fullfile('data', 's3_wind.mat'));
fs = double(Wd.fs);
seg = seg_table(fullfile('data', 's3_segments.csv'));
tb = 1/p.gnss.rate;                         % the block centred on each fix (E1G_POST: ge = imu rate / gnss rate)
offs = linspace(-tb/2, tb/2, 21);
lags = -30:0.05:30;                         % [s] CHECK: QS2 lag scan
far = 10;                                   % [s] CHECK: QS2-0 one clear peak beyond 10 s
dc = 0.2;                                   % CHECK: QS2-0 peak margin
tmax = 1;                                   % [s] CHECK: QS2-0 |tau*| bound

pil = {fullfile('results', 'env', 'r4p_seg_v5_tdb2a_Y0_cle2cm_92754.mat'), ...
       fullfile('results', 'env', 'e0cmp_seg_v5_tdb2a_Y0_cle0cm_92754.mat')};
d = dir(fullfile('results', 'env', 'cw_seg_*_cle2cmw_*.mat'));
side = cellfun(@(s) fullfile('results', 'env', s), {d.name}, 'UniformOutput', false);
files = [pil, side];
ok0 = true;
fprintf('file                                              seed   class     tau* s  c(tau*)  c(0)   max c far  corrN  corrE  offN   offE   q_obs   q_err\n');
for i = 1:numel(files)
    R = load(files{i});
    e = R.r.mis.S0.env;
    if ~isfield(e, 'e2obs') || isempty(e.e2obs) || numel(e.e2obs.t) < 30
        fprintf('%s: no E2 samples, skipped\n', files{i});
        continue;
    end
    sd = R.r.seed;
    k = find(seg.seed == sd);
    wt = double(squeeze(Wd.segs_cms(seg.row(k), 1:2, :)))/100;
    t = e.e2obs.t(:).';
    Wo = e.e2obs.W;
    c = NaN(size(lags));
    for j = 1:numel(lags)
        Wb = block_truth(wt, fs, t + lags(j), offs);
        c(j) = (corr_(Wo(1, :), Wb(1, :)) + corr_(Wo(2, :), Wb(2, :)))/2;
    end
    [cm, jm] = max(c);
    ts = lags(jm);
    cf = max(c(abs(lags - ts) >= far));
    c0 = c(abs(lags) < 1e-9);
    Wb = block_truth(wt, fs, t + ts, offs);
    dd = Wo - Wb;
    lo = e2_wind_law(t, Wo, g);
    le = e2_wind_law(t, dd, g);
    peak = abs(ts) <= tmax && cm >= cf + dc;
    [~, nm] = fileparts(files{i});
    fprintf('%-48s  %d  %-8s  %+6.2f  %6.3f  %6.3f  %6.3f    %6.3f %6.3f %+6.3f %+6.3f  %6.4f  %6.4f%s\n', nm, sd, ...
        seg.cls{k}, ts, cm, c0, cf, corr_(Wo(1, :), Wb(1, :)), corr_(Wo(2, :), Wb(2, :)), mean(dd, 2), qv(lo), qv(le), ...
        ifs(i <= numel(pil), sprintf('  gate: %s', pf(peak)), ''));
    out.lag(i) = struct('file', nm, 'seed', sd, 'tau', ts, 'c', cm, 'c0', c0, 'cfar', cf, 'off', mean(dd, 2).', ...
        'q_obs', qv(lo), 'q_err', qv(le));
    if i <= numel(pil)
        ok0 = ok0 && peak;
    end
end
fprintf('\nQS2-0 (mapping, both pilot files: |tau*| <= %g s and one clear peak): %s\n\n', tmax, pf(ok0));
out.qs2_0 = ok0;
if ~ok0
    fprintf('QS2-0 FAIL: the rest is not run.\n');
    return;
end
out.qs = qs_diag(csvdir, struct('gate0', false));
end

function W = block_truth(wt, fs, t, offs)
% the truth wind averaged over the block (offsets offs) centred on each time t; sample 1 at t = 0, linear
% interpolation (as WPN_SIMULATE reads it)
T = t(:) + offs(:).';
x = T(:).'*fs;
i0 = floor(x);
fr = x - i0;
Wi = wt(:, i0 + 1).*(1 - fr) + wt(:, min(i0 + 2, size(wt, 2))).*fr;
W = [mean(reshape(Wi(1, :), numel(t), numel(offs)), 2).'; mean(reshape(Wi(2, :), numel(t), numel(offs)), 2).'];
end

function c = corr_(a, b)
a = a - mean(a);
b = b - mean(b);
c = sum(a.*b)/sqrt(sum(a.^2)*sum(b.^2));
end

function v = qv(l)
if isempty(l)
    v = NaN;
else
    v = l.q;
end
end

function s = ifs(b, a, c)
if b
    s = a;
else
    s = c;
end
end

function s = pf(b)
if b
    s = 'PASS';
else
    s = 'FAIL';
end
end

function S = seg_table(f)
fid = fopen(f, 'r');
C = textscan(fid, '%f %f %s %s %s %s %f %f %f %f %s', 'Delimiter', ',', 'HeaderLines', 1);
fclose(fid);
S = struct('seed', C{1}, 'row', C{2});
S.cls = C{3};
end
