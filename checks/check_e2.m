function R = check_e2(set)
%CHECK_E2 Stage E2 (analysis/staged/err/E2_criteria.md): paired arm ratios per condition (L* floor
%   5 m), Wilcoxon signed-rank on the log ratio, HL + 95 % CI, at W 20 and 50. Rules E2-1 (P5),
%   E2-2 (burst non-inferiority), E2-3 (delay), E2-4 (mechanism oracles), E2-5 (sweep beyond the
%   bias at the loss). CHECK_E2(set) reads results/err/e2_<set>_*; default 'dev'.
if nargin < 1
    set = 'dev';
end
root = add_project_paths();
addpath(fullfile(root, 'experiments', 'p2'));
A = e2_arms();
names = {A.name};
Ws = [20 50];
fl = 5;      % CHECK: L* floor (as R0 / E1)
F = dir(fullfile(root, 'results', 'err', sprintf('e2_%s_F_*.mat', set)));
L = struct();
for a = names
    L.(a{1}) = zeros(0, 2);
end
nd = 0;
for i = 1:numel(F)
    row = struct();
    ok = true;
    for a = names
        f = fullfile(F(i).folder, strrep(F(i).name, '_F_', ['_' a{1} '_']));
        if ~exist(f, 'file')
            ok = false;
            break;
        end
        Z = load(f);
        if Z.r.infeasible
            ok = false;
            break;
        end
        row.(a{1}) = max([Z.r.mis.S0.Lc], fl);
    end
    if ~ok
        nd = nd + 1;
        continue;
    end
    for a = names
        L.(a{1})(end + 1, :) = row.(a{1});
    end
end
n = size(L.F, 1);
fprintf('E2 %s: %d conditions with all %d arms (%d dropped)\n', set, n, numel(names), nd);
for a = names
    fprintf('  %-5s median L* W20 %.0f m, W50 %.0f m\n', a{1}, median(L.(a{1})(:, 1)), median(L.(a{1})(:, 2)));
end
R = struct('set', set, 'n', n, 'L', L);
pairs = {'sC', 'sA'; 'sC', 'sB'; 'sCb', 'sC'; 'sCd', 'sC'; 'FOb', 'F'; 'FOw', 'F'; 'sC', 'F'; 'sCOb', 'FOb'; ...
    'sA', 'F'; 'sB', 'F'};
for k = 1:size(pairs, 1)
    for iW = 1:2
        d = log(L.(pairs{k, 1})(:, iW)./L.(pairs{k, 2})(:, iW));
        [p, ~, hl, ci] = wsr(d);
        R.cmp.([pairs{k, 1} '_' pairs{k, 2}])(iW, :) = [exp(hl), exp(ci), p];
        fprintf('  %s / %s W %d: HL %.2f [%.2f, %.2f] p %.3g\n', pairs{k, 1}, pairs{k, 2}, Ws(iW), exp(hl), ...
            exp(ci(1)), exp(ci(2)), p);
    end
end
c = R.cmp;
ok1a = all(c.sC_sA(:, 1) > 1 & c.sC_sA(:, 4) < 0.05);
ok1b = all(c.sC_sB(:, 1) > 1 & c.sC_sB(:, 4) < 0.05);
fprintf('E2-1 P5: sC > sA %s, sC > sB %s\n', pf(ok1a), pf(ok1b));
ok2 = all(c.sCb_sC(:, 2) >= 0.9);
fprintf('E2-2 burst (64 s) non-inferior to continuous (lower CI >= 0.90 at both W): %s\n', pf(ok2));
fprintf('E2-3 delay 32 s / immediate: HL %s (reported)\n', mat2str(c.sCd_sC(:, 1).', 3));
% E2-4 recovered fraction of the bias-at-loss oracle gain, conditions where the oracle helps (> 1.1)
for iW = 1:2
    g = log(L.FOb(:, iW)./L.F(:, iW));
    s = log(L.sC(:, iW)./L.F(:, iW));
    k = g > log(1.1);
    R.recovered(iW) = median(s(k)./g(k));
    fprintf('E2-4 W %d: bias oracle helps in %d / %d conditions; sC recovers median %.2f of its log gain\n', ...
        Ws(iW), sum(k), n, R.recovered(iW));
end
fprintf('E2-5 sweep beyond the bias at the loss (sCOb / FOb): HL %s, p %s\n', mat2str(c.sCOb_FOb(:, 1).', 3), ...
    mat2str(c.sCOb_FOb(:, 4).', 2));
R.pass = struct('P5_sA', ok1a, 'P5_sB', ok1b, 'burst', ok2);
save(fullfile(root, 'results', sprintf('e2_%s_summary.mat', set)), 'R', '-v7');
end

function s = pf(ok)
if ok
    s = 'PASS';
else
    s = 'FAIL';
end
end

function [p, n, hl, ci] = wsr(d)
% Wilcoxon signed-rank test (two-sided), zeros dropped; Hodges-Lehmann estimate and 95 % CI from
% the Walsh averages. Exact null if the |d| have no ties, else normal with tie correction (as R0).
d = d(:);
d = d(d ~= 0);
n = numel(d);
hl = 0;
ci = [0 0];
p = 1;
if n == 0
    return;
end
[~, o] = sort(abs(d));
rk = zeros(n, 1);
rk(o) = 1:n;
a = abs(d);
u = unique(a);
ties = numel(u) < n;
for j = 1:numel(u)
    k = a == u(j);
    rk(k) = mean(rk(k));
end
Wp = sum(rk(d > 0));
[Ii, Jj] = meshgrid(1:n);
wa = (d(Ii(Ii <= Jj)) + d(Jj(Ii <= Jj)))/2;
wa = sort(wa);
hl = median(wa);
N = numel(wa);
ci = [NaN NaN];
if ~ties
    f = zeros(1, n*(n + 1)/2 + 1);
    f(1) = 1;
    for k = 1:n
        f(k + 1:end) = f(k + 1:end) + f(1:end - k);
    end
    f = f/2^n;
    cdf = cumsum(f);
    w = round(Wp);
    pl = cdf(w + 1);
    c0 = [0, cdf];
    pu = 1 - c0(w + 1);
    p = max(0, min(1, 2*min(pl, pu)));
    kc = find(cdf > 0.025, 1) - 1;
    kc = max(kc, 1);
    if kc <= N
        ci = [wa(kc), wa(N - kc + 1)];
    end
else
    mu = n*(n + 1)/4;
    t = arrayfun(@(x) sum(a == x), u);
    sg = sqrt(n*(n + 1)*(2*n + 1)/24 - sum(t.^3 - t)/48);
    z = (Wp - mu)/sg;
    p = erfc(abs(z)/sqrt(2));
    kc = max(1, floor(mu - 1.959963984540054*sqrt(n*(n + 1)*(2*n + 1)/24)));
    if kc <= N
        ci = [wa(kc), wa(N - kc + 1)];
    end
end
end
