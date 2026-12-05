function out = qs_diag(csvdir, opt)
%QS_DIAG Stage QS (analysis/staged/env/QS_criteria.md): is E2's mean-wind q inflated in strong wind?
%   out = QS_DIAG(csvdir): csvdir holds the user's lh_features_rn.csv and lh_features_rnq.csv (interim part).
%   opt.gate0 (default true): apply QS's own mapping gate QS-0; stage QS2 (QS2_CRITERIA.md) passes false after
%   its own gate (QS2_DIAG), and the interim part runs unchanged.
%   Uses the truth wind (data/s3_wind.mat) ONLY to score the law, never inside a filter. Run from the repo root
%   after add_project_paths. Octave and MATLAB.
if nargin < 2 || isempty(opt)
    opt = struct();
end
if ~isfield(opt, 'gate0')
    opt.gate0 = true;
end
p = params_default();
w = wpr_params(p);
g = e1g_params(p, w);
Wd = load(fullfile('data', 's3_wind.mat'));
fs = double(Wd.fs);
seg = seg_table(fullfile('data', 's3_segments.csv'));

% ---- D1: the pilot pair on 92754 -----------------------------------------------------------------------------
fp = {fullfile('results', 'env', 'r4p_seg_v5_tdb2a_Y0_cle2cm_92754.mat'), ...
      fullfile('results', 'env', 'e0cmp_seg_v5_tdb2a_Y0_cle0cm_92754.mat')};
nm = {'e2cm', 'e0cm'};
row = seg.row(seg.seed == 92754);
wt = double(squeeze(Wd.segs_cms(row, 1:2, :)))/100;
for i = 1:2
    R = load(fp{i});
    e = R.r.mis.S0.env;
    t = e.e2obs.t(:).';
    Wo = e.e2obs.W;
    Wt = truth_at(wt, fs, t);
    d = Wo - Wt;
    c = [corr_(Wo(1, :), Wt(1, :)), corr_(Wo(2, :), Wt(2, :))];
    lo = e2_wind_law(t, Wo, g);
    lt = e2_wind_law(t, Wt, g);
    le = e2_wind_law(t, d, g);
    fprintf('pilot 92754 %s: n %d, t %.1f..%.1f s, t_loss %.2f\n', nm{i}, numel(t), t(1), t(end), R.r.t_loss);
    fprintf('  QS-0 corr N %.3f E %.3f | mean(obs - true) N %+.3f E %+.3f m/s | rms N %.3f E %.3f\n', c, ...
        mean(d, 2), sqrt(mean(d.^2, 2)));
    fprintf('  law logged   : %s\n', lawstr(e.e2law));
    fprintf('  law of obs   : %s\n', lawstr(lo));
    fprintf('  law of truth : %s\n', lawstr(lt));
    fprintf('  law of error : %s\n', lawstr(le));
    out.pilot(i) = struct('flyer', nm{i}, 'corr', c, 'bias', mean(d, 2).', 'obs', lo, 'truth', lt, 'err', le);
    if i == 1
        tp = t;
    end
end
qs0 = all([out.pilot.corr] >= 0.9) && all(abs([out.pilot.bias]) <= 0.5);
out.qs0 = qs0;
if ~opt.gate0
    fprintf('QS-0 not applied (the caller''s own gate holds)\n\n');
else
    fprintf('QS-0 (mapping): %s\n\n', pf(qs0));
end
if opt.gate0 && ~qs0
    fprintf('QS-0 FAIL: the truth-to-sample mapping is not trusted; the rest is not read.\n');
    return;
end

% ---- D2 / D3: q_true on the interim segments and the logged law_q --------------------------------------------
pre = rn_pre_seeds();
L = read_lawq(fullfile(csvdir, 'lh_features_rn.csv'), {'e2cm', 'e0cm'}, pre);
Lq = read_lawq(fullfile(csvdir, 'lh_features_rnq.csv'), {'e0cm'}, pre);
wins = {tp, tp(1):300, tp(1):600};
wname = {'pilot times', '1 Hz to 300 s', '1 Hz to 600 s'};
n = numel(pre);
qt = NaN(n, numel(wins));
cls = cell(n, 1);
for j = 1:n
    k = find(seg.seed == pre(j));
    cls{j} = seg.cls{k};
    wt = double(squeeze(Wd.segs_cms(seg.row(k), 1:2, :)))/100;
    for m = 1:numel(wins)
        lt = e2_wind_law(wins{m}, truth_at(wt, fs, wins{m}), g);
        if ~isempty(lt)
            qt(j, m) = lt.q;
        end
    end
end
qe2 = L.e2cm;
qe0 = L.e0cm;
qe5 = Lq.e0cm;
fprintf('seed    class     q_true(pilot t)  q_true(300)  q_true(600) | law_q e2cm  e0cm   e0cmq5\n');
for j = 1:n
    fprintf('%d  %-8s  %8.3f        %8.3f     %8.3f    | %8.3f  %6.3f  %6.3f\n', pre(j), cls{j}, qt(j, :), ...
        qe2(j), qe0(j), qe5(j));
end
C = {'light', 'moderate', 'strong'};
rho = NaN(numel(C), numel(wins));
fprintf('\nclass     median law_q(e2cm) | median q_true (pilot t, 300, 600) | rho = ratio of medians\n');
for i = 1:numel(C)
    k = strcmp(cls, C{i});
    for m = 1:numel(wins)
        rho(i, m) = med(qe2(k))/med(qt(k, m));
    end
    fprintf('%-8s  %8.3f           | %6.3f %6.3f %6.3f               | %5.2f %5.2f %5.2f\n', C{i}, med(qe2(k)), ...
        med(qt(k, 1)), med(qt(k, 2)), med(qt(k, 3)), rho(i, :));
end
rs = rho(3, 1);
rl = rho(1, 1);
infl = rs > 1.5 && rs > rl;
tru = rs >= 0.67 && rs <= 1.5;
fprintf('\nQS-INFL (rho_strong %.2f > 1.5 and > rho_light %.2f): %s\n', rs, rl, pf(infl));
fprintf('QS-TRUE (0.67 <= rho_strong <= 1.5): %s\n', pf(tru));
r20 = abs(qe0 - qe2)./max(qe2, 1e-3);
r25 = abs(qe5 - qe2)./max(qe2, 1e-3);
fprintf('side: median |law_q(e0cm) - law_q(e2cm)| / law_q(e2cm) = %.3f; e0cmq5 vs e2cm = %.3f\n', med(r20), med(r25));
fprintf('side: rho for the windows %s: light %s, moderate %s, strong %s\n', strjoin(wname, ' / '), ...
    mat2str(rho(1, :), 3), mat2str(rho(2, :), 3), mat2str(rho(3, :), 3));
out.seeds = pre;
out.cls = cls;
out.q_true = qt;
out.law_q = [qe2, qe0, qe5];
out.rho = rho;
out.infl = infl;
out.true = tru;
end

function W = truth_at(wt, fs, t)
% the truth wind at times t as wpn_simulate reads it: sample 1 at t = 0, linear interpolation
x = t(:).'*fs;
i0 = floor(x);
fr = x - i0;
W = wt(:, i0 + 1).*(1 - fr) + wt(:, min(i0 + 2, size(wt, 2))).*fr;
end

function c = corr_(a, b)
a = a - mean(a);
b = b - mean(b);
c = sum(a.*b)/sqrt(sum(a.^2)*sum(b.^2));
end

function s = lawstr(l)
if isempty(l)
    s = '(none)';
else
    s = sprintf('sig %.3f m/s, T %.2f s, q %.4f m/s/sqrt(s), sn %.3f', l.sig, l.T, l.q, l.sn);
end
end

function s = pf(b)
if b
    s = 'PASS';
else
    s = 'FAIL';
end
end

function m = med(x)
x = x(isfinite(x));
if isempty(x)
    m = NaN;
else
    m = median(x);
end
end

function S = seg_table(f)
fid = fopen(f, 'r');
C = textscan(fid, '%f %f %s %s %s %s %f %f %f %f %s', 'Delimiter', ',', 'HeaderLines', 1);
fclose(fid);
S = struct('seed', C{1}, 'row', C{2});
S.cls = C{3};
end

function L = read_lawq(f, flyers, seeds)
% law_q of each flyer at each seed (NaN when absent) from an lh_features CSV
fid = fopen(f, 'r');
h = strsplit(strtrim(fgetl(fid)), ',');
is = find(strcmp(h, 'seed'));
iF = find(strcmp(h, 'flyer'));
iq = find(strcmp(h, 'law_q'));
L = struct();
for i = 1:numel(flyers)
    L.(flyers{i}) = NaN(numel(seeds), 1);
end
while true
    s = fgetl(fid);
    if ~ischar(s)
        break;
    end
    v = strsplit(strtrim(s), ',');
    k = find(seeds == str2double(v{is}));
    if ~isempty(k) && any(strcmp(flyers, v{iF}))
        L.(v{iF})(k) = str2double(v{iq});
    end
end
fclose(fid);
end
