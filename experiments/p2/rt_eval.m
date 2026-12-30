function S = rt_eval(od, set, train, test)
%RT_EVAL Stage RT (analysis/staged/env/RT_criteria.md): the return rule (4), 2D development. E1h's flights of set
%   (default 'rt', RT_CELLS) with out-and-back trials (r.mis.S0(1).trials rows [W, tau, ok, censored], the turn
%   at time tau after the loss, stopped at the first failure). Per flight and W: tau_f = the first failing turn
%   time (Inf if none). A rule's turn time is rounded down to the grid (at least its first value); it fails
%   iff that time >= tau_f. A flight whose earliest turn (the grid's first value, 0: at once) fails cannot come
%   home by any rule ('lost'); it is excluded from the calibration and from the rules' failure rates, and
%   counted separately (revision after the pilot, RT_criteria.md).
%   Rules: R1 class + own covariance (the first 1 Hz time with sqrt(kappa c95 lambda_max(P_pos)) > W/2; kappa
%   the smallest with sum_c P(c|x) (#{i in c: kappa_i >= kappa} + 1)/(n_c + 1) <= alpha, kappa_i =
%   (W/2)^2 / (c95 max_{t < tau_f} lambda_max), -1 if no failure); R2 the same with one class; R3 class map
%   (the largest grid time t with sum_c P(c|x) (#{i in c: tau_f,i <= t} + 1)/(n_c + 1) <= alpha); R4 the same
%   with one class; references: the PX4 dead-reckoning timeout (5 s), the oracle (the last success). Cluster
%   map: CS's LDA on CS's features. Depth reached: the true distance from the loss at the turn (straight
%   branch). PASS (RT) if at both W: R1's test failure rate <= alpha, HL depth R1 / R3 and R1 / R4 with 95 %
%   CI above 1.
%   Go or return (second decision): the destination at distance Z ahead (Zv, a reported range). At the loss the
%   vehicle goes on if its guaranteed straight distance L^ >= Z, else returns by its return rule. Pairs:
%   P (CS2's L^ + R1), Cov (one-kappa covariance L^ + R2), C (CS's class-quantile map + R3), F (fixed + R4);
%   corrected as CS2. Reached: went and the true straight safe distance L* > Z (or censored); not home:
%   went and L* <= Z, or returned and the return failed. PASS (GO) if at both W: P's failure rate <= alpha at
%   every Z, and the reached rate pooled over Z, P - C and P - F, has its paired bootstrap 95 % CI above 0.
if nargin < 1 || isempty(od)
    od = fullfile('results', 'env');
end
if nargin < 2 || isempty(set)
    set = 'rt';
end
[~, ~, ~, ~, tr0, te0, grid] = cells_info();
if nargin < 3 || isempty(train)
    train = tr0;
end
if nargin < 4 || isempty(test)
    test = te0;
end
root = add_project_paths();
addpath(fullfile(root, 'checks'));
alpha = 0.05;                       % [-] CHECK: the safety level (as G4, CS, CS2)
Wv = [20 50];                       % [m] CHECK: corridor widths (as G3d)
Lfloor = 1;                         % [m] CHECK: floor of the log ratio (as G3d)
c95 = 5.991;                        % [-] SOURCE: chi-square, 2 dof, 95 % quantile
Zv = [50 100 200 400];              % [m] RANGE: distance to the destination at the loss (reported per value)
B_boot = 2000;                      % [-] CHECK: bootstrap resamples
bseed = 92401;                      % [-] CHECK: bootstrap stream (the test block's first seed)
t_px4 = 5;                          % [s] SOURCE: PX4 EKF2_NOAID_TOUT default 5e6 us (LIT_competitors.md)
classes = {'light_v5_tdb2a+vrlo', 'moderate_v5_tdb2a+vrlo', 'light_v5_tdb2a+vrmid', 'moderate_v5_tdb2a+vrmid', ...
    'light_v5_tdb2a+vrhi', 'moderate_v5_tdb2a+vrhi'};
nc = numel(classes);
A = collect(od, set, train, classes, Wv, c95, grid);
B = collect(od, set, test, classes, Wv, c95, grid);
fprintf('RT: return rule; train %d flights, test %d flights (set %s)\n', numel(A.y), numel(B.y), set);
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
Sg = nancov_(A.X - mu(A.y, :));
PB = post(B.X, mu, Sg, pri);
[~, yh] = max(PB, [], 2);
fprintf('cluster map on the test flights: accuracy %.2f\n', mean(yh(:) == B.y(:)));
% ---- self-check of the score (in time) ----
bad = 0;
for i = 1:numel(A.y)
    for q = 1:2
        if A.tf(i, q) <= grid(1)
            continue;               % lost flights: outside the score
        end
        for kq = [0.3 0.9 1.1 3]*max(A.kap(i, q), 1e-3)
            if isfinite(kq)
                fl = quant(turnt(A.F{i}, kq, Wv(q)), grid) >= A.tf(i, q);
                bad = bad + (fl ~= (kq <= A.kap(i, q)));
            end
        end
    end
end
fprintf('score self-check (failure by the rule = failure by the score), mismatches: %d\n', bad);
n = numel(B.y);
okall = true;
okgo = true;
FAILR = cell(1, 2);
for q = 1:2
    pa = A.tf(:, q) > grid(1);      % training flights that can come home at all
    ya = A.y(pa);
    ka = A.kap(pa, q);
    tfa = A.tf(pa, q);
    tfb = B.tf(:, q);
    pb = tfb > grid(1);
    k1 = mixK(ka, ones(size(ka)), 1, alpha);
    tfix = mixT(tfa, ones(size(tfa)), 1, alpha, grid);
    T = zeros(n, 6);                % turn times: R1, R2, R3, R4, PX4, oracle
    for i = 1:n
        T(i, 1) = quant(turnt(B.F{i}, mixK(ka, ya, PB(i, :), alpha), Wv(q)), grid);
        T(i, 2) = quant(turnt(B.F{i}, k1, Wv(q)), grid);
        T(i, 3) = mixT(tfa, ya, PB(i, :), alpha, grid);
        T(i, 4) = tfix;
        T(i, 5) = quant(t_px4, grid);
        T(i, 6) = B.ts(i, q);
    end
    fail = T >= repmat(tfb, 1, 6);
    fail(:, 6) = false;             % the oracle turns at its last success
    FAILR{q} = fail(:, 1:4);
    D = zeros(n, 6);
    for i = 1:n
        for r = 1:6
            D(i, r) = depth(B.F{i}, T(i, r));
        end
    end
    names = {'R1 class + own covariance', 'R2 own covariance only', 'R3 class map', 'R4 fixed', ...
        'PX4 timeout (5 s)', 'oracle'};
    np = sum(pb);
    fprintf('W %d m: lost (even the earliest turn fails): %d of %d test flights (%.3f), %d of %d training flights\n', ...
        Wv(q), n - np, n, 1 - np/n, sum(~pa), numel(pa));
    for r = 1:6
        fprintf('  %-26s not home %.3f %s, median turn %4.0f s, median depth %4.0f m\n', names{r}, mean(fail(pb, r)), ...
            wilson(mean(fail(pb, r)), np), median(T(pb, r)), median(D(pb, r)));
    end
    [h3, c3] = hlr(D(pb, 1), D(pb, 3), Lfloor);
    [h4, c4] = hlr(D(pb, 1), D(pb, 4), Lfloor);
    ok = mean(fail(pb, 1)) <= alpha && c3(1) > 1 && c4(1) > 1;
    okall = okall && ok;
    u = pb & D(:, 6) > 0;
    fprintf('  R1 depth / oracle depth: median %.2f; oracle turn / straight safe time T*: median %.2f (n %d)\n', ...
        median(max(D(u, 1), Lfloor)./D(u, 6)), median(B.ts(u, q)./B.Tstar(u, q)), sum(u));
    fprintf('  HL depth R1 / R3 %.2f [%.2f, %.2f]; R1 / R4 %.2f [%.2f, %.2f] -> %s\n', h3, c3, h4, c4, ...
        ifelse(ok, 'met', 'NOT met'));
    for c = 1:nc
        k = B.y == c & pb;
        if ~any(k)
            continue;
        end
        fprintf('    test class %-26s n %3d: R1 not home %.2f, depth %4.0f m | R3 not home %.2f, depth %4.0f m | oracle depth %4.0f m\n', ...
            classes{c}, sum(k), mean(fail(k, 1)), median(D(k, 1)), mean(fail(k, 3)), median(D(k, 3)), median(D(k, 6)));
    end
end
fprintf('DECISION RT: %s\n', ifelse(okall, 'PASS', 'FAIL'));
% ---- go or return ----
fprintf('\nGo or return (destination at Z ahead; P = CS2 L^ + R1, Cov = one kappa + R2, C = class map + R3, F = fixed + R4):\n');
rs = rand_stream(bseed);
IX = 1 + floor(stream_rand(rs, n, B_boot)*n);
pn = {'P', 'Cov', 'C', 'F'};
for q = 1:2
    pb = B.tf(:, q) > grid(1);
    ka = A.kapL(:, q);
    k1 = mixK(ka, ones(size(ka)), 1, alpha);
    Lfix = mixL(A.L(:, q), A.c(:, q), ones(size(A.y)), 1, alpha);
    Lh = zeros(n, 4);
    for i = 1:n
        Lh(i, 1) = predL(B.F{i}, mixK(ka, A.y, PB(i, :), alpha), Wv(q));
        Lh(i, 2) = predL(B.F{i}, k1, Wv(q));
        Lh(i, 3) = mixL(A.L(:, q), A.c(:, q), A.y, PB(i, :), alpha);
        Lh(i, 4) = Lfix;
    end
    fr = FAILR{q};
    REACH = zeros(n, 4, numel(Zv));
    fprintf('W %d m:\n', Wv(q));
    for iz = 1:numel(Zv)
        Z = Zv(iz);
        good = B.c(:, q) | B.L(:, q) > Z;      % going on reaches the destination
        ln = sprintf('  Z %3d m (straight reach possible %.2f; lost on return %.2f):', Z, mean(good), mean(~pb));
        for m = 1:4
            go = Lh(:, m) >= Z;
            rch = go & good;
            nh = (go & ~good) | (~go & fr(:, m) & pb);   % a return of a lost flight: not the method's failure
            REACH(:, m, iz) = rch;
            ln = [ln, sprintf(' %s go %.2f reached %.2f not home %.3f |', pn{m}, mean(go), mean(rch), mean(nh))]; %#ok<AGROW>
            if m == 1 && mean(nh) > alpha
                okgo = false;
            end
        end
        fprintf('%s\n', ln);
    end
    rp = mean(REACH, 3);            % per flight, the reached rate over Z
    for m = 3:4
        dlt = rp(:, 1) - rp(:, m);
        bt = mean(dlt(IX), 1);
        ci = [qtl(bt(:), 0.025), qtl(bt(:), 0.975)];
        okgo = okgo && ci(1) > 0;
        fprintf('  reached rate pooled over Z, P - %s: %+.3f [%+.3f, %+.3f]\n', pn{m}, mean(dlt), ci);
    end
end
fprintf('DECISION GO: %s\n', ifelse(okgo, 'PASS', 'FAIL'));
S = struct('decision', ifelse(okall, 'PASS', 'FAIL'), 'decision_go', ifelse(okgo, 'PASS', 'FAIL'));
end

function L = predL(F, kap, W)
% CS2's L^_W(kappa): the first distance where sqrt(kappa) rho exceeds W/2 (linear interpolation on the 1 Hz log
% with 0 prepended); the branch if never; 0 for kappa = Inf.
if ~isfinite(kap)
    L = 0;
    return;
end
r = sqrt(kap)*F.rho0;
j = find(r > W/2, 1);
if isempty(j)
    L = F.dmax;
    return;
end
a = (W/2 - r(j - 1))/(r(j) - r(j - 1));
L = F.d0(j - 1) + a*(F.d0(j) - F.d0(j - 1));
end

function L = mixL(Lt, ct, y, p, alpha)
% CS2's corrected class-quantile map: the largest L with sum_c p_c (#{uncensored L_i < L in c} + 1)/(n_c + 1)
% <= alpha.
cand = unique([0; Lt]);
L = 0;
for m = 1:numel(cand)
    v = 0;
    for c = 1:numel(p)
        kk = y == c;
        if p(c) == 0 || ~any(kk)
            continue;
        end
        v = v + p(c)*(sum(~ct(kk) & Lt(kk) < cand(m)) + 1)/(sum(kk) + 1);
    end
    if v <= alpha
        L = cand(m);
    else
        break;
    end
end
end

function r = maxrho(F, L)
% CS2: the largest radius (per unit sqrt(kappa)) over distances <= L, and the interpolated value at L.
d = F.d0;
rho = F.rho0;
r = max(rho(d <= L));
j = find(d > L, 1);
if ~isempty(j) && j > 1 && d(j) > d(j - 1)
    a = (L - d(j - 1))/(d(j) - d(j - 1));
    r = max(r, rho(j - 1) + a*(rho(j) - rho(j - 1)));
end
end

function v = qtl(x, p)
% Empirical quantile (linear interpolation between order statistics).
x = sort(x(:));
n = numel(x);
h = (n - 1)*p + 1;
lo = floor(h);
hi = min(lo + 1, n);
v = x(lo) + (h - lo)*(x(hi) - x(lo));
end

function [conds, seeds, e_stop, cells, train, test, grid] = cells_info()
[conds, seeds, e_stop, cells, train, test] = rt_cells();
grid = conds(1).ret.grid;
end

function D = collect(od, set, seeds, classes, Wv, c95, grid)
% E1h's flights: CS's features X and class y; per W the first failing turn time tf (Inf: none), the last success
% before it ts (0: none), the straight-line safe time Tstar (first 1 Hz error > W/2; the branch end if none),
% the score kap; the 1 Hz times, distances and covariance radius F.
D = struct('X', zeros(0, 4), 'y', zeros(0, 1), 'tf', zeros(0, 2), 'ts', zeros(0, 2), 'Tstar', zeros(0, 2), ...
    'kap', zeros(0, 2), 'F', {{}}, 'L', zeros(0, 2), 'c', false(0, 2), 'kapL', zeros(0, 2));
for ic = 1:numel(classes)
    for is = 1:numel(seeds)
        f = fullfile(od, sprintf('%s_%s_Y0_cle1h_%d.mat', set, classes{ic}, seeds(is)));
        if ~exist(f, 'file')
            continue;
        end
        Z = load(f);
        if ~isfield(Z.r, 'mis') || isempty(Z.r.mis.S0(1).env.t) || ~isfield(Z.r.mis.S0(1).env, 'dn0')
            continue;
        end
        S0 = Z.r.mis.S0(1);
        e = S0.env;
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
        Fi = struct('t', e.t, 'd', e.d, 'rho', sqrt(c95*max(lam, 0)), 'd0', [0, e.d], ...
            'rho0', [0, sqrt(c95*max(lam, 0))], 'dmax', e.d(end));
        td = S0.diverged - Z.r.t_loss;
        L = NaN(1, 2);
        cen = false(1, 2);
        kapL = NaN(1, 2);
        for q = 1:2                     % CS2's straight safe distance L* and its score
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
                kapL(q) = -1;
            else
                rm = maxrho(Fi, L(q));
                if rm <= 0
                    kapL(q) = Inf;
                else
                    kapL(q) = (Wv(q)/2/rm)^2;
                end
            end
        end
        tr = S0.trials;
        tf = Inf(1, 2);
        ts = zeros(1, 2);
        Ts = NaN(1, 2);
        kap = NaN(1, 2);
        for q = 1:2
            r = tr(tr(:, 1) == Wv(q), :);
            kf = find(r(:, 3) == 0, 1);
            if ~isempty(kf)
                tf(q) = r(kf, 2);
            end
            ks = find(r(:, 3) == 1 & r(:, 2) < tf(q), 1, 'last');
            if ~isempty(ks)
                ts(q) = r(ks, 2);
            end
            kk = find(e.e(j + 1, :) > Wv(q)/2, 1);
            if isempty(kk)
                Ts(q) = e.t(end);
            else
                Ts(q) = e.t(kk);
            end
            if ~isfinite(tf(q))
                kap(q) = -1;            % never a failure
            elseif tf(q) <= grid(1)
                kap(q) = Inf;           % the earliest turn fails: always a failure
            else
                m = max([0, Fi.rho(Fi.t < tf(q))]);
                if m <= 0
                    kap(q) = Inf;       % always a failure
                else
                    kap(q) = (Wv(q)/2/m)^2;
                end
            end
        end
        D.X(end + 1, :) = x;
        D.y(end + 1, 1) = ic;
        D.tf(end + 1, :) = tf;
        D.ts(end + 1, :) = ts;
        D.Tstar(end + 1, :) = Ts;
        D.kap(end + 1, :) = kap;
        D.F{end + 1} = Fi;
        D.L(end + 1, :) = L;
        D.c(end + 1, :) = cen;
        D.kapL(end + 1, :) = kapL;
    end
end
end

function t = turnt(F, kap, W)
% The first 1 Hz time with sqrt(kap) rho > W/2 (Inf: never in the log; kap = Inf: at once).
if ~isfinite(kap)
    t = 0;
    return;
end
j = find(sqrt(kap)*F.rho > W/2, 1);
if isempty(j)
    t = Inf;
else
    t = F.t(j);
end
end

function tq = quant(t, grid)
% Rounded down to the grid, at least its first value.
tq = grid(find(grid <= t, 1, 'last'));
if isempty(tq)
    tq = grid(1);
end
end

function d = depth(F, t)
% True distance from the loss at time t on the straight branch (linear interpolation; 0 at t = 0).
if t <= 0
    d = 0;
    return;
end
[tt, iu] = unique([0, F.t]);
dd = [0, F.d];
d = interp1(tt, dd(iu), min(t, F.t(end)));
end

function k = mixK(ka, y, p, alpha)
% Smallest kappa with sum_c p_c (#{i in c: ka_i >= kappa} + 1)/(n_c + 1) <= alpha; Inf if none.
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

function T = mixT(tf, y, p, alpha, grid)
% Largest grid time t with sum_c p_c (#{i in c: tf_i <= t} + 1)/(n_c + 1) <= alpha (the first grid value if
% none: the earliest possible turn).
T = grid(1);
for m = 1:numel(grid)
    v = 0;
    for c = 1:numel(p)
        kk = y == c;
        if p(c) == 0 || ~any(kk)
            continue;
        end
        v = v + p(c)*(sum(tf(kk) <= grid(m)) + 1)/(sum(kk) + 1);
    end
    if v <= alpha
        T = grid(m);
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
