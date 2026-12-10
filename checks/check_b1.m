function R = check_b1()
%CHECK_B1 Stage B1 (analysis/staged/B1_criteria.md): linear filter in the loop vs E0-std under
%   model mismatch. Cells: b1a (corrected A1e; E0 runs of A1d), b1b linear-drag truth, b1c
%   heading 3 deg, b1d / b1e estimator drag -/+15 %. Per cell x W: r = L*_lin / L*_E0 (floor
%   5 m), Wilcoxon signed-rank on log r, HL ratio + 95 % CI; PASS if median r >= 1.10 and
%   p < 0.05 in every cell x W.
root = add_project_paths();
Ws = [20 50];
fl = 5;
cells = {'b1a', 'light', 'a1d', 'b1a_lin'; 'b1a', 'moderate', 'a1d', 'b1a_lin'; ...
    'b1b', 'light', 'b1b_e0', 'b1b_lin'; 'b1b', 'moderate', 'b1b_e0', 'b1b_lin'; ...
    'b1c', 'moderate', 'b1c_e0', 'b1c_lin'; 'b1d', 'moderate', 'b1d_e0', 'b1d_lin'; ...
    'b1e', 'moderate', 'b1e_e0', 'b1e_lin'};
ok = true;
R = struct('cells', {cells}, 'res', []);
for k = 1:size(cells, 1)
    F = dir(fullfile(root, 'results', 'p2', [cells{k, 4} '_' cells{k, 2} '_*.mat']));
    Le = []; Ll = [];
    for i = 1:numel(F)
        L1 = load(fullfile(F(i).folder, F(i).name));
        f0 = fullfile(F(i).folder, strrep(F(i).name, [cells{k, 4} '_'], [cells{k, 3} '_']));
        if L1.r.infeasible || ~exist(f0, 'file')
            continue;
        end
        L0 = load(f0);
        j = size(Ll, 1) + 1;
        for iW = 1:2
            Ll(j, iW) = L1.r.mis.S0(iW).L_lin; %#ok<AGROW>
            Le(j, iW) = L0.r.mis.S0(iW).Lc; %#ok<AGROW>
        end
    end
    for iW = 1:2
        lr = log(max(Ll(:, iW), fl)./max(Le(:, iW), fl));
        [p, nz, hl, ci] = wsr(lr);
        mr = median(exp(lr));
        pass = mr >= 1.10 && p < 0.05;
        ok = ok && pass;
        fprintf('%s %-8s W %d (n %d): linear %.0f m, E0 %.0f m | median r %.3f, HL %.3f [%.3f, %.3f], p %.3g -> %s\n', ...
            cells{k, 1}, cells{k, 2}, Ws(iW), size(Ll, 1), median(Ll(:, iW)), median(Le(:, iW)), mr, exp(hl), ...
            exp(ci(1)), exp(ci(2)), p, pf(pass));
        R.res = [R.res; struct('cell', cells{k, 1}, 'cls', cells{k, 2}, 'W', Ws(iW), 'n', size(Ll, 1), ...
            'lin', median(Ll(:, iW)), 'e0', median(Le(:, iW)), 'med_r', mr, 'p', p, 'pass', pass)];
    end
end
R.ok = ok;
save(fullfile(root, 'results', 'b1_summary.mat'), 'R', '-v7');
fprintf('\nB1 (every cell x W: median r >= 1.10, p < 0.05): %s\n', pf(ok));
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
