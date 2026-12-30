function S = v3_summary(od, fv)
%V3_SUMMARY Stage V3 (analysis/staged/env/V3_criteria.md): E2 v3 (e2s, E2 v2 + loss smoothing) against E2 v2 and the
%   competitors on S3's 150 segments, final pass. L*_W as S3B_SUMMARY (W = 20, 50 m); rho(60) by OC_NEES.
%   Rules (fixed before the run):
%     G-tail    the 5 % quantile of E2 v3's L* >= VB(s)'s, in strong wind and over all 150 segments, at both W;
%     G-noloss  E2 v3 / E2 v2 (paired HL on L*) >= 0.97 in >= 5 of the 6 (class, W) points;
%     G-honest  E2 v3's rho(60) in [0.67, 1.5] in >= 2 of 3 classes.
%   V3 PASS = all three -> E2 v3 replaces E2 v2 as ours.
%   v3_summary(od, 'e2r'): the same reading and rules for E2 v4 (V4_criteria.md).
%   Logged: E2 v3 / best competitor; 5 % and 10 % quantiles per class; 10 s drift rate on TD's worst segments.
if nargin < 1 || isempty(od)
    od = fullfile('results', 'env');
end
root = add_project_paths();
addpath(fullfile(root, 'checks'));
[conds, seeds, ~, cells] = s3_cells();
tab = conds(1).seg_table;
if nargin < 2 || isempty(fv)
    fv = 'e2s';
end
fl = {fv, 'e2o', 'e0p', 'iaer', 'iaert', 'vb', 'vbt'};
names = {'E2 v3', 'E2 v2', 'E0 (PX4)', 'IAE-R', 'IAE-R(s)', 'VB', 'VB(s)'};
if strcmp(fv, 'e2r')
    names{1} = 'E2 v4';
elseif strcmp(fv, 'e2m')
    names{1} = 'E2 DM';
elseif strcmp(fv, 'e2c')
    names{1} = 'E2 YC';
end
cmp = 3:7;
ivb = 7;
Wv = [20 50];
Lfloor = 1;                         % [m] CHECK: as S3B_SUMMARY
TDW = [92796 92755 92781 92729 92769 92793 92707 92775 92716 92783 92660 92789 92654 92785 92760 92758 92770 ...
    92767 92799];                   % TD's (TD.md) worst segments of E2 v2 at W 20 or W 50 (logged only)
nf = numel(fl);
ns = numel(seeds);
L = NaN(ns, nf, 2);
N = NaN(ns, nf);
R = NaN(ns, nf);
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
        e = o.S.env;
        k = find(e.t > o.t_entry - Z.r.t_loss);
        if isempty(k)
            continue;
        end
        ee = e.e(j + 1, k);
        for q = 1:2
            kk = find(ee > Wv(q)/2, 1);
            if isempty(kk)
                L(is, im, q) = e.d(k(end));
            else
                L(is, im, q) = e.d(k(kk));
            end
        end
        if numel(k) >= 11
            R(is, im) = (ee(11) - ee(1))/(e.t(k(11)) - e.t(k(1)));
        end
        if im <= 2
            qn = oc_nees(e, j, o.t_entry - Z.r.t_loss, 60);
            N(is, im) = qn.nees;
        end
    end
end
cl = {tab.cls};
fprintf('%s (%s) on S3''s segments, final pass, seeds %d-%d\n', names{1}, fv, seeds(1), seeds(end));
fprintf('missing files per flyer (%s): %s\n', strjoin(names, ', '), mat2str(Mi));
nl = 0;
nh = 0;
tq = true;
for ic = 1:numel(cells)
    k = strcmp(cl, cells(ic).wind);
    fprintf('\n%s (%d segments)\n', cells(ic).wind, sum(k));
    fprintf('  flyer      | median L* W20 / W50 [m] | 5 %% / 10 %% quantile W20 | W50 [m]\n');
    for im = 1:nf
        fprintf('  %-10s | %5.0f %5.0f | %4.0f %4.0f | %4.0f %4.0f\n', names{im}, nmed(L(k, im, 1)), nmed(L(k, im, 2)), ...
            nq(L(k, im, 1), 0.05), nq(L(k, im, 1), 0.10), nq(L(k, im, 2), 0.05), nq(L(k, im, 2), 0.10));
    end
    r60 = nmed(N(k, 1))/1.386;
    nh = nh + (r60 >= 0.67 && r60 <= 1.5);
    fprintf('  rho(60): E2 v3 %.2f, E2 v2 %.2f\n', r60, nmed(N(k, 2))/1.386);
    for q = 1:2
        R2 = hlr(L(k, 1, q), L(k, 2, q), Lfloor);
        nl = nl + (R2.hl >= 0.97);
        md = arrayfun(@(m) nmed(L(k, m, q)), cmp);
        [~, ib] = max(md);
        ib = cmp(ib);
        R1 = hlr(L(k, 1, q), L(k, ib, q), Lfloor);
        fprintf('  W %d: E2 v3 / E2 v2 %.2f [%.2f, %.2f]; [logged] E2 v3 / best (%s) %.2f [%.2f, %.2f]\n', Wv(q), R2.hl, ...
            R2.lo, R2.hi, names{ib}, R1.hl, R1.lo, R1.hi);
        if strcmp(cells(ic).wind, 'strong')
            ok = nq(L(k, 1, q), 0.05) >= nq(L(k, ivb, q), 0.05);
            tq = tq && ok;
            fprintf('        G-tail strong: 5 %% quantile E2 v3 %.0f vs VB(s) %.0f m: %s\n', nq(L(k, 1, q), 0.05), ...
                nq(L(k, ivb, q), 0.05), pf(ok));
        end
    end
end
for q = 1:2
    ok = nq(L(:, 1, q), 0.05) >= nq(L(:, ivb, q), 0.05);
    tq = tq && ok;
    fprintf('\nall 150, W %d: 5 %% quantile E2 v3 %.0f, E2 v2 %.0f, VB(s) %.0f m: G-tail %s', Wv(q), nq(L(:, 1, q), 0.05), ...
        nq(L(:, 2, q), 0.05), nq(L(:, ivb, q), 0.05), pf(ok));
end
it = ismember(seeds, TDW);
fprintf('\n[logged] TD''s worst segments (%d): median 10 s drift rate E2 v3 %.2f, E2 v2 %.2f, VB(s) %.2f m/s; median L* W50 E2 v3 %.0f, E2 v2 %.0f m\n', ...
    sum(it), nmed(R(it, 1)), nmed(R(it, 2)), nmed(R(it, ivb)), nmed(L(it, 1, 2)), nmed(L(it, 2, 2)));
fprintf('\nRules (V3_criteria.md / V4_criteria.md): G-tail %s; G-noloss %d of 6 (>= 5) %s; G-honest %d of 3 (>= 2) %s\n', pf(tq), nl, ...
    pf(nl >= 5), nh, pf(nh >= 2));
fprintf('%s %s\n', upper(strrep(names{1}, 'E2 v', 'V')), pf(tq && nl >= 5 && nh >= 2));
S = struct('L', L, 'nees60', N, 'drift', R, 'tail', tq, 'noloss', nl, 'honest', nh);
end

function v = nq(x, p)
x = sort(x(~isnan(x)));
v = NaN;
if ~isempty(x)
    v = x(max(1, ceil(p*numel(x))));
end
end

function s = pf(b)
s = 'FAIL';
if b
    s = 'PASS';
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
