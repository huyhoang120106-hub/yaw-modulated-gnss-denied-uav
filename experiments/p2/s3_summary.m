function S = s3_summary(od)
%S3_SUMMARY PLAN_v5 S3 (analysis/staged/env/S3_criteria.md; development gate): E2 on measured wind segments, final
%   pass only, per class. L*_W (W = 20, 50 m; floor 1 m; NM's rule) and the consistency ratio rho(tau) = median NEES
%   / 1.386 at tau = 30, 60, 120 s after the entry (OC_NEES). Rules (fixed before the run): G1 E2's rho(60) in
%   [0.67, 1.5] in >= 2 of 3 classes; G2 E2 / best competitor (largest median L* in the class and W; paired HL)
%   >= 0.90 in >= 5 of the 6 (class, W) points. Logged: every flyer's rho, E2 / E1h and / E1hd, E2's law at the
%   entry, the share entered.
if nargin < 1 || isempty(od)
    od = fullfile('results', 'env');
end
root = add_project_paths();
addpath(fullfile(root, 'checks'));
[conds, seeds, ~, cells, mains] = s3_cells();
[~, ~, ~, ~, mx] = s3_cells('extra');
tab = conds(1).seg_table;
fl = [{mains.name}, {mx.name}];
names = {'E2', 'E1h', 'E1hd', 'E0 (PX4)', 'IAE-R', 'IAE-R(s)', 'VB', 'VB(s)', 'E1h q x10', 'E2 + drift corr.'};
cmp = 4:8;
Wv = [20 50];
Lfloor = 1;
taus = [30 60 120];
nf = numel(fl);
ns = numel(seeds);
L = NaN(ns, nf, 2);
N = NaN(ns, nf, numel(taus));
EN = NaN(ns, nf);
law = NaN(ns, 3);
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
        if isempty(o)
            EN(is, im) = 0;
            continue;
        end
        EN(is, im) = o.entered;
        if ~o.entered || isempty(o.S)
            continue;
        end
        j = find(strcmp(Z.r.bank, fl{im}), 1);
        L(is, im, :) = lfin(o, Z.r.t_loss, j, Wv);
        q = oc_nees(o.S.env, j, o.t_entry - Z.r.t_loss, taus);
        N(is, im, :) = q.nees;
        if im == 1 && isfield(o.S.env, 'e2law') && ~isempty(o.S.env.e2law)
            law(is, :) = [o.S.env.e2law.sig, o.S.env.e2law.T, o.S.env.e2law.q];
        end
    end
end
cl = {tab.cls};
fprintf('S3: E2 on measured wind segments (NM mission, final pass), seeds %d-%d\n', seeds(1), seeds(end));
fprintf('missing files per flyer (%s): %s\n', strjoin(names, ', '), mat2str(Mi));
g1 = 0;
g2 = 0;
for ic = 1:numel(cells)
    k = strcmp(cl, cells(ic).wind);
    fprintf('\n%s (%d segments)\n', cells(ic).wind, sum(k));
    fprintf('  flyer      entered | median L* W20 / W50 [m] | rho(30) rho(60) rho(120)\n');
    for im = 1:nf
        if Mi(im) == ns
            continue;
        end
        r = arrayfun(@(it) nmed(N(k, im, it)), 1:numel(taus))/1.386;   % per horizon (was pooled over the horizons: fixed 2026-11-30)
        fprintf('  %-9s  %.2f | %5.0f %5.0f | %5.2f %5.2f %5.2f\n', names{im}, nmean(EN(k, im)), nmed(L(k, im, 1)), ...
            nmed(L(k, im, 2)), r);
    end
    r60 = nmed(N(k, 1, 2))/1.386;
    g1 = g1 + (r60 >= 0.67 && r60 <= 1.5);
    for q = 1:2
        md = arrayfun(@(m) nmed(L(k, m, q)), cmp);
        [~, ib] = max(md);
        ib = cmp(ib);
        R = hlr(L(k, 1, q), L(k, ib, q), Lfloor);
        R1 = hlr(L(k, 1, q), L(k, 2, q), Lfloor);
        R2 = hlr(L(k, 1, q), L(k, 3, q), Lfloor);
        R9 = hlr(L(k, 1, q), L(k, 9, q), Lfloor);
        R10 = hlr(L(k, 10, q), L(k, 1, q), Lfloor);
        g2 = g2 + (R.hl >= 0.90);
        fprintf('  W %d: E2 / best (%s) %.2f [%.2f, %.2f] (%d); / E1h %.2f; / E1hd %.2f; / E1h q x10 %.2f [%.2f, %.2f]\n', ...
            Wv(q), names{ib}, R.hl, R.lo, R.hi, R.n, R1.hl, R2.hl, R9.hl, R9.lo, R9.hi);
        if Mi(10) < ns
            fprintf('        (E2 + drift corr.) / E2 %.2f [%.2f, %.2f] (%d)  [logged]\n', R10.hl, R10.lo, R10.hi, R10.n);
        end
    end
    fprintf('  E2 law at the entry (median): sigma %.2f m/s, T %.0f s, q %.3f m/s/sqrt(s)\n', nmed(law(k, 1)), ...
        nmed(law(k, 2)), nmed(law(k, 3)));
end
fprintf('\nRules (S3_criteria.md): G1 rho(60) of E2 in [0.67, 1.5] in %d of 3 classes (>= 2): %s\n', g1, ...
    pf(g1 >= 2));
fprintf('G2 E2 / best competitor >= 0.90 in %d of 6 points (>= 5): %s\n', g2, pf(g2 >= 5));
fprintf('S3 %s\n', pf(g1 >= 2 && g2 >= 5));
S = struct('L', L, 'nees', N, 'entered', EN, 'law', law);
end

function s = pf(b)
s = 'FAIL';
if b
    s = 'PASS';
end
end

function L = lfin(o, t_loss, j, Wv)
L = NaN(1, numel(Wv));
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
    else
        L(q) = dk(kk);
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
x = x(~isnan(x));
m = NaN;
if ~isempty(x)
    m = mean(x);
end
end
