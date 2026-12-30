function S = cs2_eval(od, train, test)
%CS2_EVAL Stage CS2 (analysis/staged/env/CS2_criteria.md): the cluster map's class (CS) combined with E1h's own
%   position covariance per flight. No new flight; data, classes, features, classifier and L* as CS_EVAL.
%   Prediction: L^_W(kappa) = distance flown when sqrt(kappa c95 lambda_max(P_pos)) first exceeds W/2 (as G4).
%   Score of a training flight: kappa_i = (W/2)^2 / max over [0, L*] of c95 lambda_max (a miss iff kappa <=
%   kappa_i: at equality the radius only touches W/2); censored: -1 (never a miss); L* = 0: Inf. Scale of a
%   test flight: the smallest kappa with sum_c P(c|x) (#{i in c: kappa_i >= kappa} + 1)/(n_c + 1) <= alpha
%   (split-conformal finite-sample term).
%   Comparators with the same correction: CS's class-quantile map, one fixed distance; printed also: one
%   kappa for all, kappa per G4b measured-vibration group, the CS2 class oracle, CS's uncorrected map.
%   PASS (CS2) if at both W: CS2 miss <= alpha, HL CS2 / CS map and CS2 / fixed with 95 % CI above 1.
if nargin < 1 || isempty(od)
    od = fullfile('results', 'env');
end
if nargin < 2 || isempty(train)
    train = {struct('set', 'v3', 'fn', @v3_cells, 'seeds', []), struct('set', 'ohr', 'fn', @ohr_cells, 'seeds', [])};
end
if nargin < 3 || isempty(test)
    test = {struct('set', 'g3f', 'fn', @g3f_cells, 'seeds', []), struct('set', 'sc', 'fn', @sc_cells, 'seeds', [])};
end
root = add_project_paths();
addpath(fullfile(root, 'checks'));
alpha = 0.05;                       % [-] CHECK: the safety level (as G4, CS)
Wv = [20 50];                       % [m] CHECK: corridor widths (as G3d)
Lfloor = 1;                         % [m] CHECK: floor of the log ratio (as G3d)
c95 = 5.991;                        % [-] SOURCE: chi-square, 2 dof, 95 % quantile
g_bounds = [0.6 1.3];               % [m/s^2] CHECK: G4b's measured-vibration group bounds (V1 groups)
classes = {'light_v5_tdb2a+vrlo', 'moderate_v5_tdb2a+vrlo', 'light_v5_tdb2a+vrmid', 'moderate_v5_tdb2a+vrmid', ...
    'light_v5_tdb2a+vrhi', 'moderate_v5_tdb2a+vrhi'};
nc = numel(classes);
A = collect(od, train, classes, Wv, c95);
B = collect(od, test, classes, Wv, c95);
fprintf('CS2: cluster-map class + E1h''s own covariance per flight; train %d flights, test %d flights\n', ...
    numel(A.y), numel(B.y));
fprintf('training flights per class: %s; test: %s\n', mat2str(accumarray(A.y(:), 1, [nc 1]).'), ...
    mat2str(accumarray(B.y(:), 1, [nc 1]).'));
% ---- cluster map: CS's LDA, unchanged ----
mu = NaN(nc, size(A.X, 2));
for c = 1:nc
    if any(A.y == c)
        mu(c, :) = nanmean_(A.X(A.y == c, :));
    end
end
pri = accumarray(A.y(:), 1, [nc 1]).'/numel(A.y);
R = A.X - mu(A.y, :);
Sg = nancov_(R);
PB = post(B.X, mu, Sg, pri);
[~, yh] = max(PB, [], 2);
fprintf('cluster map on the test flights: accuracy %.2f\n', mean(yh(:) == B.y(:)));
% self-check: on the training flights, L^(kappa) > L* exactly when kappa <= kappa_i (score definition)
bad = 0;
for i = 1:numel(A.y)
    for q = 1:2
        for kq = [0.3 0.9 1.1 3]*max(A.kap(i, q), 1e-3)
            if isfinite(kq)
                Lh = predL(A.F{i}, kq, Wv(q));
                ms = ~A.c(i, q) && Lh > A.L(i, q) + 1e-6;
                if ms ~= (kq <= A.kap(i, q))
                    bad = bad + 1;
                    Fi = A.F{i};
                    fprintf('  mismatch %s W %d: kappa/kappa_i %.1f, kappa_i %.4g, L* %.2f m, L^ %.4g m, branch %.2f m, NaN radius %d, d decreasing %d, numel d / radius %d / %d\n', ...
                        A.fn{i}, Wv(q), kq/A.kap(i, q), A.kap(i, q), A.L(i, q), Lh, Fi.dmax, sum(~isfinite(Fi.rho)), ...
                        sum(diff(Fi.d) < 0), numel(Fi.d), numel(Fi.rho));
                end
            end
        end
    end
end
fprintf('score self-check (miss by prediction = miss by score), mismatches: %d\n', bad);
A.g = 1 + (A.sm >= g_bounds(1)) + (A.sm >= g_bounds(2));
B.g = 1 + (B.sm >= g_bounds(1)) + (B.sm >= g_bounds(2));
n = numel(B.y);
okall = true;
for q = 1:2
    ka = A.kap(:, q);
    Lt = A.L(:, q);
    ct = A.c(:, q);
    Lb = B.L(:, q);
    cb = B.c(:, q);
    Lfix = mixL(Lt, ct, ones(size(Lt)), 1, alpha, true);
    k1 = mixK(ka, ones(size(ka)), 1, alpha);
    Lcs2 = zeros(n, 1);
    Lora = zeros(n, 1);
    Lmap = zeros(n, 1);
    Lmap0 = zeros(n, 1);
    Lone = zeros(n, 1);
    Lg4b = zeros(n, 1);
    for i = 1:n
        e = zeros(1, nc);
        e(B.y(i)) = 1;
        Lcs2(i) = predL(B.F{i}, mixK(ka, A.y, PB(i, :), alpha), Wv(q));
        Lora(i) = predL(B.F{i}, mixK(ka, A.y, e, alpha), Wv(q));
        Lmap(i) = mixL(Lt, ct, A.y, PB(i, :), alpha, true);
        Lmap0(i) = mixL(Lt, ct, A.y, PB(i, :), alpha, false);
        Lone(i) = predL(B.F{i}, k1, Wv(q));
        eg = zeros(1, 3);
        eg(B.g(i)) = 1;
        Lg4b(i) = predL(B.F{i}, mixK(ka, A.g, eg, alpha), Wv(q));
    end
    fprintf('  non-finite L^ on the test flights (CS2, CS map, G4b groups, one kappa): %d %d %d %d\n', ...
        sum(~isfinite(Lcs2)), sum(~isfinite(Lmap)), sum(~isfinite(Lg4b)), sum(~isfinite(Lone)));
    mr = @(L) mean(~cb & L > Lb);
    m2 = mr(Lcs2);
    [h1, c1] = hlr(Lcs2, Lmap, Lfloor);
    [h2, c2] = hlr(Lcs2, Lfix*ones(n, 1), Lfloor);
    ok = m2 <= alpha && c1(1) > 1 && c2(1) > 1;
    okall = okall && ok;
    u = ~cb & Lb > 0;
    fprintf('W %d m:\n', Wv(q));
    fprintf('  CS2 (class + own covariance): miss %.3f %s, median L^ %.0f m, median L^/L* %.2f\n', m2, wilson(m2, n), ...
        median(Lcs2), median(max(Lcs2(u), Lfloor)./Lb(u)));
    fprintf('  CS map (corrected):           miss %.3f %s, median L^ %.0f m, median L^/L* %.2f\n', mr(Lmap), ...
        wilson(mr(Lmap), n), median(Lmap), median(max(Lmap(u), Lfloor)./Lb(u)));
    fprintf('  fixed (corrected):            miss %.3f %s, L^ %.0f m\n', mr(Lfix*ones(n, 1)), ...
        wilson(mr(Lfix*ones(n, 1)), n), Lfix);
    fprintf('  covariance, one kappa:        miss %.3f, median L^ %.0f m (kappa %.3g)\n', mr(Lone), median(Lone), k1);
    fprintf('  covariance, G4b groups:       miss %.3f, median L^ %.0f m\n', mr(Lg4b), median(Lg4b));
    fprintf('  CS2 class oracle:             miss %.3f, median L^ %.0f m\n', mr(Lora), median(Lora));
    fprintf('  CS map uncorrected (CS):      miss %.3f, median L^ %.0f m\n', mr(Lmap0), median(Lmap0));
    fprintf('  HL CS2 / CS map %.2f [%.2f, %.2f]; CS2 / fixed %.2f [%.2f, %.2f] -> %s\n', h1, c1, h2, c2, ...
        ifelse(ok, 'met', 'NOT met'));
    for c = 1:nc
        k = B.y == c;
        if ~any(k)
            continue;
        end
        fprintf('    test class %-26s n %3d: CS2 miss %.2f, median L^ %.0f m | CS map miss %.2f, median %.0f m | median true L* %.0f m\n', ...
            classes{c}, sum(k), mean(~cb(k) & Lcs2(k) > Lb(k)), median(Lcs2(k)), mean(~cb(k) & Lmap(k) > Lb(k)), ...
            median(Lmap(k)), median(Lb(k)));
    end
end
fprintf('DECISION CS2: %s\n', ifelse(okall, 'PASS', 'FAIL'));
S = struct('decision', ifelse(okall, 'PASS', 'FAIL'));
end

function D = collect(od, sets, classes, Wv, c95)
% E1h's flights: CS's features X, class y, L* and censoring per W, plus the 1 Hz covariance radius, the score
% kappa_i per W and the measured vibration level.
D = struct('X', zeros(0, 4), 'y', zeros(0, 1), 'L', zeros(0, 2), 'c', false(0, 2), 'kap', zeros(0, 2), ...
    'sm', zeros(0, 1), 'F', {{}}, 'fn', {{}});
for k = 1:numel(sets)
    s = sets{k};
    [~, s0] = s.fn();
    seeds = s.seeds;
    if isempty(seeds)
        seeds = s0;
    end
    for ic = 1:numel(classes)
        for is = 1:numel(seeds)
            f = fullfile(od, sprintf('%s_%s_Y0_cle1h_%d.mat', s.set, classes{ic}, seeds(is)));
            if ~exist(f, 'file')
                continue;
            end
            Z = load(f);
            if ~isfield(Z.r, 'mis') || isempty(Z.r.mis.S0(1).env.t) || ~isfield(Z.r.mis.S0(1).env, 'dn0')
                continue;
            end
            S0 = Z.r.mis.S0(1);
            e = S0.env;
            td = S0.diverged - Z.r.t_loss;
            j = find(strcmp(Z.r.bank, 'e1h'), 1);
            x = NaN(1, 4);
            x(1) = log(sqrt(mean(e.dn0)));
            if isfield(e, 'e1w') && ~isempty(e.e1w) && all(isfinite(e.e1w))
                x(2) = log(max(e.e1w(1), 1e-3));
                x(3) = log(e.e1w(2));
            end
            if isfield(e, 'e1cal') && ~isempty(e.e1cal) && e.e1cal.ok
                x(4) = norm(e.e1cal.w);
            end
            Pp = e.Pp(3*j + (1:3), :);
            lam = (Pp(1, :) + Pp(3, :))/2 + sqrt(((Pp(1, :) - Pp(3, :))/2).^2 + Pp(2, :).^2);
            Fi = struct('d', [0, e.d], 'rho', [0, sqrt(c95*max(lam, 0))], 'dmax', e.d(end));
            L = NaN(1, 2);
            cen = false(1, 2);
            kap = NaN(1, 2);
            for q = 1:2
                kk = find(e.e(j + 1, :) > Wv(q)/2, 1);
                if isfinite(td) && td < 0
                    L(q) = 0;
                elseif isempty(kk)
                    L(q) = e.d(end);
                    cen(q) = true;
                else
                    d = [0, e.d];
                    v = [0, e.e(j + 1, :)];
                    jj = kk + 1;
                    a = (Wv(q)/2 - v(jj - 1))/(v(jj) - v(jj - 1));
                    L(q) = d(jj - 1) + a*(d(jj) - d(jj - 1));
                end
                if cen(q)
                    kap(q) = -1;            % never a miss
                else
                    rm = maxrho(Fi, L(q));
                    if rm <= 0
                        kap(q) = Inf;
                    else
                        kap(q) = (Wv(q)/2/rm)^2;
                    end
                end
            end
            D.X(end + 1, :) = x;
            D.y(end + 1, 1) = ic;
            D.L(end + 1, :) = L;
            D.c(end + 1, :) = cen;
            D.kap(end + 1, :) = kap;
            D.sm(end + 1, 1) = sqrt(mean(e.dn0));
            D.F{end + 1} = Fi;
            [~, D.fn{end + 1}] = fileparts(f);
        end
    end
end
end

function r = maxrho(F, L)
% Largest radius (per unit sqrt(kappa)) on [0, L]: the samples up to L and the interpolated value at L.
d = F.d;
rho = F.rho;
k = d <= L;
r = max(rho(k));
j = find(d > L, 1);
if ~isempty(j) && j > 1 && d(j) > d(j - 1)
    a = (L - d(j - 1))/(d(j) - d(j - 1));
    r = max(r, rho(j - 1) + a*(rho(j) - rho(j - 1)));
end
end

function L = predL(F, kap, W)
% L^_W(kappa): first distance where sqrt(kappa) rho exceeds W/2 (linear interpolation); the branch if never;
% 0 for kappa = Inf (no scale meets the level).
if ~isfinite(kap)
    L = 0;
    return;
end
r = sqrt(kap)*F.rho;
j = find(r > W/2, 1);
if isempty(j)
    L = F.dmax;
    return;
end
a = (W/2 - r(j - 1))/(r(j) - r(j - 1));
L = F.d(j - 1) + a*(F.d(j) - F.d(j - 1));
end

function k = mixK(ka, y, p, alpha)
% Smallest kappa with sum_c p_c (#{i in c: ka_i >= kappa} + 1)/(n_c + 1) <= alpha; Inf if none. The
% candidates sit just above each score (a flight is a miss at kappa <= ka_i).
cand = unique([0; ka(isfinite(ka) & ka >= 0)*(1 + 1e-9)]);
k = Inf;
for m = 1:numel(cand)
    v = 0;
    for c = 1:numel(p)
        kk = y == c;
        if p(c) == 0 || ~any(kk)
            continue;
        end
        v = v + p(c)*(sum(ka(kk) >= cand(m)) + 1)/(sum(kk) + 1);
    end
    if v <= alpha
        k = cand(m);
        return;
    end
end
end

function L = mixL(Lt, ct, y, p, alpha, corr)
% Largest L with sum_c p_c F_c(L) <= alpha; F_c(L) = #{uncensored L_i < L in c} / n_c, or with the
% finite-sample term (# + 1)/(n_c + 1) if corr. Classes with p_c = 0 or no flight are skipped.
cand = unique([0; Lt]);
L = 0;
for m = 1:numel(cand)
    v = 0;
    for c = 1:numel(p)
        kk = y == c;
        if p(c) == 0 || ~any(kk)
            continue;
        end
        nb = sum(~ct(kk) & Lt(kk) < cand(m));
        if corr
            v = v + p(c)*(nb + 1)/(sum(kk) + 1);
        else
            v = v + p(c)*nb/sum(kk);
        end
    end
    if v <= alpha
        L = cand(m);
    else
        break;
    end
end
end

function [h, ci] = hlr(La, Lb, Lfloor)
% Paired HL ratio La / Lb with its 95 % CI (WSR_HL on the log ratios).
lr = log(max(La, Lfloor)./max(Lb, Lfloor));
if any(lr ~= 0)
    [~, ~, hl, c] = wsr_hl(lr(:).');
else
    hl = 0;
    c = [0 0];
end
h = exp(hl);
ci = exp(c);
end

function P = post(X, mu, Sg, pri)
% LDA posteriors with missing features marginalised (as CS_EVAL).
n = size(X, 1);
nc = numel(pri);
P = zeros(n, nc);
for i = 1:n
    k = isfinite(X(i, :));
    lg = -Inf(1, nc);
    for c = 1:nc
        if pri(c) == 0
            continue;
        end
        d = X(i, k) - mu(c, k);
        lg(c) = -0.5*d*(Sg(k, k)\d.') + log(pri(c));
    end
    lg = lg - max(lg);
    P(i, :) = exp(lg)/sum(exp(lg));
end
end

function m = nanmean_(X)
m = zeros(1, size(X, 2));
for j = 1:size(X, 2)
    x = X(isfinite(X(:, j)), j);
    m(j) = mean(x);
end
end

function C = nancov_(R)
p = size(R, 2);
C = zeros(p);
for a = 1:p
    for b = 1:p
        k = isfinite(R(:, a)) & isfinite(R(:, b));
        C(a, b) = sum(R(k, a).*R(k, b))/max(sum(k) - 1, 1);
    end
end
C = (C + C.')/2 + 1e-9*eye(p);
end

function s = wilson(p, n)
z = 1.96;
c = (p + z^2/(2*n))/(1 + z^2/n);
h = z*sqrt(p*(1 - p)/n + z^2/(4*n^2))/(1 + z^2/n);
s = sprintf('[%.3f, %.3f]', max(c - h, 0), min(c + h, 1));
end

function s = ifelse(c, a, b)
if c
    s = a;
else
    s = b;
end
end
