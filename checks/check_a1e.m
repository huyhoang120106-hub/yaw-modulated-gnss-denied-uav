function R = check_a1e()
%CHECK_A1E Stage A1e (analysis/staged/A1e_criteria.md, T11): the linear filter in the loop vs
%   E0-std on the same dev seeds. Reads results/p2/a1e_<cls>_<seed>.mat (L_lin, linear filter
%   controlling) and results/p2/a1d_<cls>_<seed>.mat (E0 in the loop: S0 Lc; shadow L_lin).
%   Per class x W: r = L*_lin / L*_E0 (floor v x 1 s), Wilcoxon signed-rank on log r (exact /
%   tie-corrected normal), Hodges-Lehmann ratio and 95 % CI; pass if median r > 1 and p < 0.05.
root = add_project_paths();
Ws = [20 50];
fl = 5;
A = load(fullfile(root, 'results', 'a1c_summary.mat'));
bd = median(A.R.B.d);
ok = true;
R = struct();
for cls = {'light', 'moderate'}
    F = dir(fullfile(root, 'results', 'p2', ['a1e_' cls{1} '_*.mat']));
    Lin = []; Le = []; Ls = [];
    for i = 1:numel(F)
        L1 = load(fullfile(F(i).folder, F(i).name));
        L0 = load(fullfile(F(i).folder, strrep(F(i).name, 'a1e_', 'a1d_')));
        if L1.r.infeasible
            continue;
        end
        j = size(Lin, 1) + 1;
        for iW = 1:2
            Lin(j, iW) = L1.r.mis.S0(iW).L_lin; %#ok<AGROW>
            Le(j, iW) = L0.r.mis.S0(iW).Lc; %#ok<AGROW>
            Ls(j, iW) = L0.r.mis.S0(iW).L_lin; %#ok<AGROW>
        end
    end
    fprintf('\n=== %s: %d seeds, %d non-finite\n', cls{1}, size(Lin, 1), sum(any(~isfinite(Lin), 2)));
    for iW = 1:2
        lr = log(max(Lin(:, iW), fl)./max(Le(:, iW), fl));
        [p, nz, hl, ci] = wsr(lr);
        mr = median(exp(lr));
        pass = mr > 1 && p < 0.05;
        ok = ok && pass;
        extra = '';
        if strcmp(cls{1}, 'moderate')
            extra = sprintf(' | in-loop / bound (d) %.2f', median(Lin(:, iW))/bd(iW));
        end
        fprintf(['W %d: in-loop %.0f m, E0 %.0f m, shadow %.0f m | in-loop/E0 median %.3f, HL %.3f [%.3f, %.3f], ' ...
            'p %.3g (nonzero %d) -> %s%s\n'], Ws(iW), median(Lin(:, iW)), median(Le(:, iW)), median(Ls(:, iW)), ...
            mr, exp(hl), exp(ci(1)), exp(ci(2)), p, nz, pf(pass), extra);
    end
    R.(cls{1}) = struct('Lin', Lin, 'Le', Le, 'Ls', Ls);
end
R.ok = ok;
save(fullfile(root, 'results', 'a1e_summary.mat'), 'R', '-v7');
fprintf('\nA1e T11 (all four cells): %s\n', pf(ok));
end

function [p, n, hl, ci] = wsr(d)
% Wilcoxon signed-rank test (two-sided) on d, zeros dropped; Hodges-Lehmann estimate and
% 95 % CI from the Walsh averages. Exact null distribution if the |d| have no ties, else the
% normal approximation with tie correction.
d = d(:);
d = d(d ~= 0);
n = numel(d);
hl = NaN;
ci = [NaN NaN];
p = NaN;
if n == 0
    return;
end
[~, o] = sort(abs(d));
rk = zeros(n, 1);
rk(o) = 1:n;
a = abs(d);
u = unique(a);
ties = numel(u) < n;
for j = 1:numel(u)                  % mid-ranks
    k = a == u(j);
    rk(k) = mean(rk(k));
end
Wp = sum(rk(d > 0));
[Ii, Jj] = meshgrid(1:n);
wa = (d(Ii(Ii <= Jj)) + d(Jj(Ii <= Jj)))/2;
wa = sort(wa);
hl = median(wa);
N = numel(wa);
if ~ties
    % exact distribution of W+ by dynamic programming over the ranks 1..n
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
    p = min(1, 2*min(pl, pu));
    kc = find(cdf > 0.025, 1) - 1;  % critical value: P(W+ <= kc - 1) <= 0.025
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

function s = pf(b)
if b
    s = 'PASS';
else
    s = 'FAIL';
end
end
