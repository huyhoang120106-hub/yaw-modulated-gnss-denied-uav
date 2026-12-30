function R = check_b1g()
%CHECK_B1G Stage B1g part 2 (analysis/staged/B1g_criteria.md). r = L*_Lg / L*_E0 per seed
%   (floor 5 m), Wilcoxon signed-rank on log r, HL + 95 % CI. G1: T_med, both classes x W,
%   median r >= 1.10 and p < 0.05. G2: same in every robustness cell x W. PASS = G1 and G2.
%   Reported: Lg vs L0 (T_med), low / high airspeed halves, bounds B_g (drag law unknown) and
%   B_k (known) per T_med seed: Lg / B_g, E0 / B_g, B_g / B_k.
root = add_project_paths();
for d = {'wpr', 'wpn'}
    addpath(fullfile(root, 'experiments', d{1}));
end
fl = 5;
Ws = [20 50];
cells = {'G1', 'med', 'light'; 'G1', 'med', 'moderate'; 'G2', 'lo', 'moderate'; 'G2', 'hi', 'moderate'; ...
    'G2', 'Q', 'moderate'; 'G2', 'L', 'moderate'; 'G2', 'L', 'light'};
ok = true(1, 2);
R = struct('res', []);
for k = 1:size(cells, 1)
    [Lg, E, va] = pairs(root, ['g_' cells{k, 2} '_lg'], ['g_' cells{k, 2} '_e0'], cells{k, 3});
    lo = va < median(va);
    for iW = 1:2
        lr = log(max(Lg(:, iW), fl)./max(E(:, iW), fl));
        [p, ~, hl, ci] = wsr(lr);
        mr = median(exp(lr));
        pass = mr >= 1.10 && p < 0.05;
        g = 1 + strcmp(cells{k, 1}, 'G2');
        ok(g) = ok(g) && pass;
        fprintf(['%s T_%-3s %-8s W %d (n %d): Lg %.0f m, E0 %.0f m | median r %.3f, HL %.3f [%.3f, %.3f], ' ...
            'p %.3g -> %s | r low-va %.2f high-va %.2f\n'], cells{k, 1}, cells{k, 2}, cells{k, 3}, Ws(iW), ...
            size(Lg, 1), median(Lg(:, iW)), median(E(:, iW)), mr, exp(hl), exp(ci(1)), exp(ci(2)), p, pf(pass), ...
            exp(median(lr(lo))), exp(median(lr(~lo))));
        R.res = [R.res; struct('rule', cells{k, 1}, 'truth', cells{k, 2}, 'cls', cells{k, 3}, 'W', Ws(iW), ...
            'n', size(Lg, 1), 'lg', median(Lg(:, iW)), 'e0', median(E(:, iW)), 'med_r', mr, 'p', p, 'pass', pass)];
    end
end
R.G1 = ok(1);
R.G2 = ok(2);
fprintf('\nG1 (T_med): %s   G2 (robustness): %s   B1g: %s\n\n', pf(ok(1)), pf(ok(2)), pf(all(ok)));
% reported: Lg vs L0 and the bounds (T_med)
p = params_default();
w = wpr_params(p);
n = wpn_params(p);
c = sk8_px4_params(p);
p = wpn_sk8px4(p, w, c, 'WORST');
T = textscan(fileread(fullfile(root, 'data', 'motus_days.csv')), '%s %s %f %f %f %f %f %s', 'Delimiter', ',', 'HeaderLines', 1);
for cls = {'light', 'moderate'}
    [Lg, L0] = pairs(root, 'g_med_lg', 'g_med_l0', cls{1});
    for iW = 1:2
        lr = log(max(Lg(:, iW), fl)./max(L0(:, iW), fl));
        [p0, ~, hl, ci] = wsr(lr);
        fprintf('Lg vs L0 T_med %-8s W %d: Lg %.0f, L0 %.0f m, HL %.3f [%.3f, %.3f], p %.3g\n', cls{1}, Ws(iW), ...
            median(Lg(:, iW)), median(L0(:, iW)), exp(hl), exp(ci(1)), exp(ci(2)), p0);
    end
    F = dir(fullfile(root, 'results', 'p2', ['g_med_e0_' cls{1} '_*.mat']));
    Bq = [];
    for i = 1:numel(F)
        Z = load(fullfile(F(i).folder, F(i).name));
        fg = fullfile(F(i).folder, strrep(F(i).name, 'g_med_e0_', 'g_med_lg_'));
        if Z.r.infeasible || ~exist(fg, 'file')
            continue;
        end
        G = load(fg);
        r = Z.r;
        if strcmp(cls{1}, 'moderate')
            wb = r.params.wbar;
            sg = r.params.sigma_u;
        else
            wb = r.params.w_mean;
            day = r.params.wind_source.file(end - 19:end - 10);
            sg = T{4}(strcmp(T{1}, day));
        end
        P = a1b_params(p, c, n, 5, wb, sg);
        Mg = diag(P.D2);
        P.mixed = true;
        P.D1 = diag([0.80; 0.75].*Mg*10);   % T_med truth (criteria)
        P.D2 = diag((1 - [0.80; 0.75]).*Mg);
        P.sD1 = 0.25*diag(P.D1);
        P.sD2 = 0.55*diag(P.D2);
        Bg = a1b_bound(P, [], Ws, 200, r.seed);
        P.sD1 = [0; 0];
        P.sD2 = [0; 0];
        Bk = a1b_bound(P, [], Ws, 200, r.seed);
        Bq(end + 1, :) = [Bg.Lmed(:).', Bk.Lmed(:).', [G.r.mis.S0.L_lin], [r.mis.S0.Lc]]; %#ok<AGROW>
    end
    for iW = 1:2
        fprintf(['bounds T_med %-8s W %d (n %d): B_g %.0f m, B_k %.0f m (B_g/B_k %.2f) | Lg/B_g %.2f, ' ...
            'E0/B_g %.2f\n'], cls{1}, Ws(iW), size(Bq, 1), median(Bq(:, iW)), median(Bq(:, 2 + iW)), ...
            median(Bq(:, iW)./Bq(:, 2 + iW)), median(Bq(:, 4 + iW)./Bq(:, iW)), median(Bq(:, 6 + iW)./Bq(:, iW)));
    end
    R.(['bounds_' cls{1}]) = Bq;
end
R.ok = all(ok);
save(fullfile(root, 'results', 'b1g_summary.mat'), 'R', '-v7');
end

function [A, B, va] = pairs(root, ta, tb, cls)
F = dir(fullfile(root, 'results', 'p2', [ta '_' cls '_*.mat']));
A = []; B = []; va = [];
for i = 1:numel(F)
    X = load(fullfile(F(i).folder, F(i).name));
    fb = fullfile(F(i).folder, strrep(F(i).name, [ta '_'], [tb '_']));
    if X.r.infeasible || ~exist(fb, 'file')
        continue;
    end
    Y = load(fb);
    j = size(A, 1) + 1;
    A(j, :) = lstar(X.r.mis.S0); %#ok<AGROW>
    B(j, :) = lstar(Y.r.mis.S0); %#ok<AGROW>
    va(j) = X.r.airspeed; %#ok<AGROW>
end
end

function L = lstar(S0)
% the filter that flew: L_lin when the linear filter was in the loop, else E0's Lc
L = [S0.L_lin];
if all(isnan(L))
    L = [S0.Lc];
end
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
