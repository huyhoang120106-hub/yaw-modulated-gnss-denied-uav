function S = cs_eval(od, train, test)
%CS_EVAL Stage CS (analysis/staged/env/CS_criteria.md): the cluster map (2) and the safety map (3) of PLAN_v4,
%   built from flights already flown (no new flight), E1h flying, real coloured vibration.
%   Features, measured by the vehicle itself in the GNSS phase (no truth): log of its vibration level s_meas
%   (env.dn0), log of its measured gust intensity and time constant (env.e1w), and the mean wind speed of its
%   drag calibration (env.e1cal.w). Truth class: the flight's cell (wind regime x vibration group, 6 classes).
%   Cluster map: a Gaussian Bayes classifier (pooled covariance, LDA; missing features marginalised), class
%   priors from the training flights; output P(class | features).
%   Safety map: per class and W, the empirical distribution of the true safe distance L* on the training
%   flights. Guaranteed distance of a test flight: the largest L with sum_c P(c) F_c(L) <= alpha (alpha = 5 %),
%   F_c the class CDF (censored flights count as beyond their branch).
%   Baselines: one fixed guaranteed distance for all (the alpha quantile of all training L*); the true-class
%   oracle (the vehicle knowing its class exactly). Printed: classifier accuracy and Brier score against the
%   prior; per W the test miss rate (with Wilson CI) and the median guaranteed distance of the map, the fixed
%   baseline and the oracle; the paired HL ratio map / fixed. PASS (CS) if at both W the map's test miss rate
%   is <= alpha and the HL ratio map / fixed has its 95 % CI above 1.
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
alpha = 0.05;                       % [-] CHECK: the safety level (as G4)
Wv = [20 50];                       % [m] CHECK: corridor widths (as G3d)
Lfloor = 1;                         % [m] CHECK: floor of the log ratio (as G3d)
classes = {'light_v5_tdb2a+vrlo', 'moderate_v5_tdb2a+vrlo', 'light_v5_tdb2a+vrmid', 'moderate_v5_tdb2a+vrmid', ...
    'light_v5_tdb2a+vrhi', 'moderate_v5_tdb2a+vrhi'};
A = collect(od, train, classes, Wv);
B = collect(od, test, classes, Wv);
fprintf('CS: cluster map and safety map from E1h''s own measurements; train %d flights, test %d flights\n', ...
    numel(A.y), numel(B.y));
fprintf('training flights per class: %s; test: %s\n', mat2str(accumarray(A.y(:), 1, [6 1]).'), ...
    mat2str(accumarray(B.y(:), 1, [6 1]).'));
% ---- cluster map: LDA ----
mu = zeros(6, size(A.X, 2));
for c = 1:6
    mu(c, :) = nanmean_(A.X(A.y == c, :));
end
R = A.X - mu(A.y, :);
Sg = nancov_(R);
pri = accumarray(A.y(:), 1, [6 1]).'/numel(A.y);
PB = post(B.X, mu, Sg, pri);
[~, yh] = max(PB, [], 2);
acc = mean(yh(:) == B.y(:));
Y = full(sparse(1:numel(B.y), B.y, 1, numel(B.y), 6));
brier = mean(sum((PB - Y).^2, 2));
brier0 = mean(sum((repmat(pri, numel(B.y), 1) - Y).^2, 2));
[~, cmax] = max(pri);
fprintf('cluster map on the test flights: accuracy %.2f (the most frequent training class %.2f); Brier %.3f (prior-only %.3f)\n', ...
    acc, mean(B.y(:) == cmax), brier, brier0);
fprintf('confusion (rows truth, columns predicted):\n');
disp(accumarray([B.y(:), yh(:)], 1, [6 6]));
% ---- safety map ----
okall = true;
for q = 1:2
    Lt = A.L(:, q);
    ct = A.c(:, q);
    Lfix = qcens(Lt, ct, alpha);
    n = numel(B.y);
    Lmap = zeros(n, 1);
    Lora = zeros(n, 1);
    for i = 1:n
        Lmap(i) = mixq(A, q, PB(i, :), alpha);
        e = zeros(1, 6);
        e(B.y(i)) = 1;
        Lora(i) = mixq(A, q, e, alpha);
    end
    Lb = B.L(:, q);
    cb = B.c(:, q);
    mm = mean(~cb & Lmap > Lb);
    mf = mean(~cb & Lfix > Lb);
    mo = mean(~cb & Lora > Lb);
    lr = log(max(Lmap, Lfloor)./max(Lfix, Lfloor));
    if any(lr ~= 0)
        [~, ~, hl, ci] = wsr_hl(lr(:).');
    else
        hl = 0;
        ci = [0 0];
    end
    ok = mm <= alpha && exp(ci(1)) > 1;
    okall = okall && ok;
    fprintf('W %d m: map miss %.3f %s, median L^ %.0f m | fixed %.0f m (miss %.3f) | class oracle median %.0f m (miss %.3f) | map / fixed HL %.2f [%.2f, %.2f] -> %s\n', ...
        Wv(q), mm, wilson(mm, n), median(Lmap), Lfix, mf, median(Lora), mo, exp(hl), exp(ci(1)), exp(ci(2)), ...
        ifelse(ok, 'met', 'NOT met'));
    for c = 1:6
        k = B.y == c;
        if ~any(k)
            continue;
        end
        fprintf('    test class %-26s n %3d: map miss %.2f, median L^ %.0f m, median true L* %.0f m\n', classes{c}, ...
            sum(k), mean(~cb(k) & Lmap(k) > Lb(k)), median(Lmap(k)), median(Lb(k)));
    end
end
fprintf('DECISION CS: %s\n', ifelse(okall, 'PASS', 'FAIL'));
S = struct('mu', mu, 'Sg', Sg, 'pri', pri, 'acc', acc, 'brier', brier, 'decision', ifelse(okall, 'PASS', 'FAIL'));
end

function D = collect(od, sets, classes, Wv)
% E1h's flights: features X (n x 4), truth class y, true L* per W and its censoring.
D = struct('X', zeros(0, 4), 'y', zeros(0, 1), 'L', zeros(0, 2), 'c', false(0, 2));
for k = 1:numel(sets)
    s = sets{k};
    [conds, s0] = s.fn();
    seeds = s.seeds;
    if isempty(seeds)
        seeds = s0;
    end
    H = conds(1).horizon;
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
            L = NaN(1, 2);
            cen = false(1, 2);
            for q = 1:2
                kk = find(e.e(j + 1, :) > Wv(q)/2, 1);
                if isfinite(td) && td < 0
                    L(q) = 0;
                elseif isempty(kk)
                    L(q) = e.d(end);
                    cen(q) = true;
                else
                    t = [0, e.t];
                    d = [0, e.d];
                    v = [0, e.e(j + 1, :)];
                    jj = kk + 1;
                    a = (Wv(q)/2 - v(jj - 1))/(v(jj) - v(jj - 1));
                    L(q) = d(jj - 1) + a*(d(jj) - d(jj - 1));
                end
            end
            D.X(end + 1, :) = x;
            D.y(end + 1, 1) = ic;
            D.L(end + 1, :) = L;
            D.c(end + 1, :) = cen;
            if H < 0
                disp(H);            % (horizon unused here; kept for the record)
            end
        end
    end
end
end

function P = post(X, mu, Sg, pri)
% LDA posteriors with missing features marginalised.
n = size(X, 1);
P = zeros(n, 6);
for i = 1:n
    k = isfinite(X(i, :));
    lg = -Inf(1, 6);
    for c = 1:6
        if pri(c) == 0
            continue;               % a class without training flights has prior 0
        end
        d = X(i, k) - mu(c, k);
        lg(c) = -0.5*d*(Sg(k, k)\d.') + log(pri(c));
    end
    lg = lg - max(lg);
    P(i, :) = exp(lg)/sum(exp(lg));
end
end

function L = mixq(A, q, p, alpha)
% Largest L with sum_c p_c F_c(L) <= alpha; F_c the empirical CDF of the class's training L* (censored flights
% beyond their branch: never below any L up to it).
cand = unique([0; A.L(:, q)]);
L = 0;
for k = 1:numel(cand)
    v = 0;
    for c = 1:6
        kk = A.y == c;
        if ~any(kk) || p(c) == 0
            continue;
        end
        Lc = A.L(kk, q);
        cc = A.c(kk, q);
        v = v + p(c)*mean(~cc & Lc < cand(k));
    end
    if v <= alpha
        L = cand(k);
    else
        break;
    end
end
end

function L = qcens(Lt, ct, alpha)
% The alpha quantile of all training L* (censored beyond their branch), as MIXQ with one class.
cand = unique([0; Lt]);
L = 0;
for k = 1:numel(cand)
    if mean(~ct & Lt < cand(k)) <= alpha
        L = cand(k);
    else
        break;
    end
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
% Pooled covariance from pairwise-complete residuals.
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
