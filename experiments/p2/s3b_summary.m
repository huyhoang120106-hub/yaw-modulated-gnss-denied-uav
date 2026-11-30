function S = s3b_summary(od)
%S3B_SUMMARY Stage S3b (analysis/staged/env/S3b_criteria.md; development gate): E2 v2 (bank member e2o, its wind law
%   from the OBSERVED wind) on S3's 150 measured segments and seeds, final pass only, per class; the other flyers are
%   read from S3's files. As S3_SUMMARY with E2 v2 in E2's place: L*_W (W = 20, 50 m; floor 1 m), rho(tau) = median
%   NEES / 1.386 at tau = 30, 60, 120 s after the entry (OC_NEES). Rules (S3's, fixed before the run): G1 E2 v2's
%   rho(60) in [0.67, 1.5] in >= 2 of 3 classes; G2 E2 v2 / best competitor (largest median L* among E0, IAE-R,
%   IAE-R(s), VB, VB(s) in the class and W; paired HL) >= 0.90 in >= 5 of the 6 points. Logged: E2 v2 / E2,
%   E2 v2 / E1h q x10, both laws at the entry, every flyer's rho, the share entered.
if nargin < 1 || isempty(od)
    od = fullfile('results', 'env');
end
root = add_project_paths();
addpath(fullfile(root, 'checks'));
[conds, seeds, ~, cells] = s3_cells();
tab = conds(1).seg_table;
fl = {'e2o', 'e2', 'e1hqw10', 'e0p', 'iaer', 'iaert', 'vb', 'vbt'};
names = {'E2 v2', 'E2', 'E1h q x10', 'E0 (PX4)', 'IAE-R', 'IAE-R(s)', 'VB', 'VB(s)'};
cmp = 4:8;
Wv = [20 50];
Lfloor = 1;
taus = [30 60 120];
nf = numel(fl);
ns = numel(seeds);
L = NaN(ns, nf, 2);
N = NaN(ns, nf, numel(taus));
EN = NaN(ns, nf);
law = NaN(ns, 4, 2);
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
        if im <= 2 && isfield(o.S.env, 'e2law') && ~isempty(o.S.env.e2law)
            l = o.S.env.e2law;
            law(is, :, im) = [l.sig, l.T, l.q, l.sn];
        end
    end
end
cl = {tab.cls};
fprintf('S3b: E2 v2 (law from the observed wind) on S3''s measured wind segments (NM mission, final pass), seeds %d-%d\n', ...
    seeds(1), seeds(end));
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
        r = arrayfun(@(it) nmed(N(k, im, it)), 1:numel(taus))/1.386;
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
        R2 = hlr(L(k, 1, q), L(k, 2, q), Lfloor);
        R3 = hlr(L(k, 1, q), L(k, 3, q), Lfloor);
        g2 = g2 + (R.hl >= 0.90);
        fprintf('  W %d: E2 v2 / best (%s) %.2f [%.2f, %.2f] (%d); / E2 %.2f [%.2f, %.2f]; / E1h q x10 %.2f [%.2f, %.2f]\n', ...
            Wv(q), names{ib}, R.hl, R.lo, R.hi, R.n, R2.hl, R2.lo, R2.hi, R3.hl, R3.lo, R3.hi);
    end
    for im = 1:2
        fprintf('  %s law at the entry (median): sigma %.2f m/s, T %.0f s, q %.3f m/s/sqrt(s), s_n %.2f m/s\n', names{im}, ...
            nmed(law(k, 1, im)), nmed(law(k, 2, im)), nmed(law(k, 3, im)), nmed(law(k, 4, im)));
    end
end
fprintf('\nRules (S3b_criteria.md = S3''s): G1 rho(60) of E2 v2 in [0.67, 1.5] in %d of 3 classes (>= 2): %s\n', g1, ...
    pf(g1 >= 2));
fprintf('G2 E2 v2 / best competitor >= 0.90 in %d of 6 points (>= 5): %s\n', g2, pf(g2 >= 5));
fprintf('S3b %s\n', pf(g1 >= 2 && g2 >= 5));
S = struct('L', L, 'nees', N, 'entered', EN, 'law', law, 'g1', g1, 'g2', g2);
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
