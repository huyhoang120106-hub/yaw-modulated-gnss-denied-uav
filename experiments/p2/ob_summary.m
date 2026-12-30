function S = ob_summary(od)
%OB_SUMMARY Stage OB (analysis/staged/env/OB_criteria.md): the oracle-based performance bound on S3's 150 measured
%   segments (final pass of the NM mission), from the files of the two oracles on E2 v2 (O-init e2oi, O-full e2of),
%   of E2 v2 (S3b) and of the competitors (S3). Measure: L*_W = the distance from the entry until the TRUE error
%   first exceeds W/2 (W = 20, 50 m; floor 1 m; the end of the logged pass if never: "censored"), as S3B_SUMMARY.
%   Per class and W, paired Hodges-Lehmann ratios with 95 % CIs:
%     R1 = O-init / best competitor (the competitor with the largest median L* among E0 (PX4), IAE-R, IAE-R(s), VB,
%          VB(s) in that class and W), the bound's room;
%     R2 = O-init / E2 v2, how far ours is from the bound;
%     logged: E2 v2 / best, O-full / O-init (the part of the error due to the wind after the loss), censored shares,
%     the oracles' wind error at / through the final-pass loss (mechanics).
%   Labels per point (fixed before the run): C  R1 >= 3; B  R1 >= 2 and its CI lower bound > 1.5; A  R1's CI upper
%   bound < 2; D  R2's CI upper bound < 1.15. Decision, the first that holds in >= 4 of the 6 points, in this order:
%   C -> keep searching for a better estimator; B -> re-examine where the estimator can improve (O-init vs E2 v2);
%   A or D -> the bound direction, on to S4; otherwise no conclusion (to the user).
if nargin < 1 || isempty(od)
    od = fullfile('results', 'env');
end
root = add_project_paths();
addpath(fullfile(root, 'checks'));
[conds, seeds, ~, cells] = s3_cells();
tab = conds(1).seg_table;
fl = {'e2oi', 'e2of', 'e2o', 'e0p', 'iaer', 'iaert', 'vb', 'vbt'};
names = {'O-init', 'O-full', 'E2 v2', 'E0 (PX4)', 'IAE-R', 'IAE-R(s)', 'VB', 'VB(s)'};
cmp = 4:8;
Wv = [20 50];
Lfloor = 1;                         % [m] CHECK: as S3B_SUMMARY
nf = numel(fl);
ns = numel(seeds);
L = NaN(ns, nf, 2);
Cn = NaN(ns, nf, 2);                % censored: never above W/2 in the logged pass
EW = NaN(ns, 2, 2);                 % oracles: wind error [m/s] at the final-pass loss / max through it
Mi = zeros(1, nf);
for is = 1:ns
    for im = 1:nf
        f = fullfile(od, sprintf('s3_seg_v5_tdb2a_Y0_cl%s_%d.mat', fl{im}, seeds(is)));
        if ~exist(f, 'file')
            Mi(im) = Mi(im) + 1;
            continue;
        end
        Z = load(f);
        o = Z.r.mis.mr(strcmp({Z.r.mis.mr.leg}, 'nm'));
        if isempty(o) || ~o.entered || isempty(o.S)
            continue;
        end
        j = find(strcmp(Z.r.bank, fl{im}), 1);
        [L(is, im, :), Cn(is, im, :)] = lfin(o, Z.r.t_loss, j, Wv);
        if im <= 2 && isfield(o.S.env, 'ewf0') && ~isempty(o.S.env.ewf0)
            EW(is, im, :) = [o.S.env.ewf0, o.S.env.ewfmax];
        end
    end
end
cl = {tab.cls};
fprintf('OB: oracle-based performance bound, L* on the final pass, seeds %d-%d\n', seeds(1), seeds(end));
fprintf('missing files per flyer (%s): %s\n', strjoin(names, ', '), mat2str(Mi));
fprintf('oracle mechanics (median wind error [m/s] at the final-pass loss / max through it): O-init %.2f / %.2f, O-full %.2f / %.2f\n', ...
    nmed(EW(:, 1, 1)), nmed(EW(:, 1, 2)), nmed(EW(:, 2, 1)), nmed(EW(:, 2, 2)));
lab = zeros(4, 1);                  % counts of points labelled C, B, A, D
R1all = NaN(numel(cells), 2, 3);
R2all = R1all;
for ic = 1:numel(cells)
    k = strcmp(cl, cells(ic).wind);
    fprintf('\n%s (%d segments)\n', cells(ic).wind, sum(k));
    fprintf('  flyer      | median L* W20 / W50 [m] | censored W20 / W50\n');
    for im = 1:nf
        if Mi(im) == ns
            continue;
        end
        fprintf('  %-10s | %5.0f %5.0f | %4.2f %4.2f\n', names{im}, nmed(L(k, im, 1)), nmed(L(k, im, 2)), ...
            nmean(Cn(k, im, 1)), nmean(Cn(k, im, 2)));
    end
    for q = 1:2
        md = arrayfun(@(m) nmed(L(k, m, q)), cmp);
        [~, ib] = max(md);
        ib = cmp(ib);
        R1 = hlr(L(k, 1, q), L(k, ib, q), Lfloor);
        R2 = hlr(L(k, 1, q), L(k, 3, q), Lfloor);
        R3 = hlr(L(k, 3, q), L(k, ib, q), Lfloor);
        R4 = hlr(L(k, 2, q), L(k, 1, q), Lfloor);
        R1all(ic, q, :) = [R1.hl, R1.lo, R1.hi];
        R2all(ic, q, :) = [R2.hl, R2.lo, R2.hi];
        lc = [R1.hl >= 3, R1.hl >= 2 && R1.lo > 1.5, R1.hi < 2, R2.hi < 1.15];
        lab = lab + lc(:);
        tg = 'CBAD';
        fprintf('  W %d: R1 O-init / best (%s) %.2f [%.2f, %.2f] (%d); R2 O-init / E2 v2 %.2f [%.2f, %.2f]; labels %s\n', ...
            Wv(q), names{ib}, R1.hl, R1.lo, R1.hi, R1.n, R2.hl, R2.lo, R2.hi, tg(lc));
        fprintf('        [logged] E2 v2 / best %.2f [%.2f, %.2f]; O-full / O-init %.2f [%.2f, %.2f]\n', R3.hl, R3.lo, ...
            R3.hi, R4.hl, R4.lo, R4.hi);
    end
end
fprintf('\nLabels in 6 points: C (R1 >= 3) %d, B (R1 >= 2, CI lower > 1.5) %d, A (R1 CI upper < 2) %d, D (R2 CI upper < 1.15) %d\n', lab);
if lab(1) >= 4
    dec = 'C: keep searching for a better estimator';
elseif lab(2) >= 4
    dec = 'B: re-examine where the estimator can improve (O-init vs E2 v2)';
elseif lab(3) >= 4 || lab(4) >= 4
    dec = 'A/D: the bound direction, on to S4';
else
    dec = 'none: no conclusion, to the user';
end
fprintf('OB decision (OB_criteria.md): %s\n', dec);
S = struct('L', L, 'censored', Cn, 'ew', EW, 'labels', lab, 'decision', dec, 'R1', R1all, 'R2', R2all, ...
    'names', {names});
end

function [L, c] = lfin(o, t_loss, j, Wv)
L = NaN(1, numel(Wv));
c = NaN(1, numel(Wv));
e2 = o.S.env;
k = e2.t > o.t_entry - t_loss;
dk = e2.d(k);
if isempty(dk)
    return;
end
for q = 1:numel(Wv)
    kk = find(e2.e(j + 1, k) > Wv(q)/2, 1);
    if isempty(kk)
        L(q) = dk(end);
        c(q) = 1;
    else
        L(q) = dk(kk);
        c(q) = 0;
    end
end
end

function R = hlr(a, b, Lf)
a = a(:);
b = b(:);
a(a < Lf) = Lf;
b(b < Lf) = Lf;
k = ~isnan(a) & ~isnan(b);
lr = log(a(k)./b(k));
R = struct('hl', NaN, 'lo', NaN, 'hi', NaN, 'n', sum(k));
if R.n >= 5 && any(lr ~= 0)
    [~, ~, hl, ci] = wsr_hl(lr(:).');
    R.hl = exp(hl);
    R.lo = exp(ci(1));
    R.hi = exp(ci(2));
elseif R.n >= 5
    R.hl = 1;
    R.lo = 1;
    R.hi = 1;
end
end

function m = nmed(x)
x = x(:);
x = x(~isnan(x));
m = NaN;
if ~isempty(x)
    m = median(x);
end
end

function m = nmean(x)
x = x(:);
x = x(~isnan(x));
m = NaN;
if ~isempty(x)
    m = mean(x);
end
end
