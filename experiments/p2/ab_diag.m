function S = ab_diag(od, seeds, sets)
%AB_DIAG Stage AB follow-up (analysis/staged/env/AB.md): where does E1h's gust measurement help or hurt? No flight.
%   Pairs E1h (G3f files, set 'g3f') with E1h-no-gust (AB files, set 'ab', flyer e1hg) on G3f's cells and seeds.
%   Per flight and W: lr = log(L*(E1h) / L*(no-gust)) (L* as G3F_SUMMARY, floored at 1 m; pairs censored in both
%   left out). Per flight (E1h, at the loss, its own measurements): the measured gust intensity sigma and time
%   constant tau (env.e1w), the measured vibration s_meas (env.dn0); for both flyers the wind error at the loss
%   |w_hat - w_true| (env.ewl, truth for logging) and the velocity error |v0| (fit of the position error over
%   1-10 s after the loss, as SC_SUMMARY). Printed: per cell the medians; pooled over all cells, the Spearman
%   correlation of lr with log sigma, log tau and log s_meas; lr per quintile of each (HL with 95 % CI).
%   sets (optional): {E1h's set, no-gust's set}, default {'g3f', 'ab'}.
if nargin < 1 || isempty(od)
    od = fullfile('results', 'env');
end
root = add_project_paths();
addpath(fullfile(root, 'checks'));
[conds, s0, ~, cells] = g3f_cells();
if nargin < 2 || isempty(seeds)
    seeds = s0;
end
H = conds(1).horizon;
Wv = [20 50];                       % [m] CHECK: corridor widths (as G3d)
nc = numel(cells);
ns = numel(seeds);
X = NaN(nc, ns, 3);                 % E1h's sigma, tau, s_meas
LR = NaN(nc, ns, 2);
EW = NaN(nc, ns, 2);                % |ewl| E1h, no-gust
V0 = NaN(nc, ns, 2);                % |v0| E1h, no-gust
if nargin < 3 || isempty(sets)
    sets = {'g3f', 'ab'};
end
fl = {sets{1}, 'e1h'; sets{2}, 'e1hg'};
for ic = 1:nc
    c = cells(ic);
    tag = sprintf('%s_v%d_%s', c.wind, round(c.speed), c.model);
    for is = 1:ns
        L = NaN(2, 2);
        T = NaN(2, 2);
        ok = true;
        for k = 1:2
            f = fullfile(od, sprintf('%s_%s_Y0_cl%s_%d.mat', fl{k, 1}, tag, fl{k, 2}, seeds(is)));
            if ~exist(f, 'file')
                ok = false;
                break;
            end
            Z = load(f);
            if ~isfield(Z.r, 'mis') || isempty(Z.r.mis.S0(1).env.t)
                ok = false;
                break;
            end
            S0 = Z.r.mis.S0(1);
            e = S0.env;
            td = S0.diverged - Z.r.t_loss;
            ks = e.t <= 30;
            vg = median(diff([0, e.d(ks)])./diff([0, e.t(ks)]));
            if ~(isfinite(td) && td < 0) && abs(vg/c.speed - 1) > 0.5
                td = -1;                % speed fault (as G3f)
            end
            j = find(strcmp(Z.r.bank, fl{k, 2}), 1);
            [T(k, :), L(k, :)] = t_eps(e.t, e.d, e.e(j + 1, :), Wv/2, H, td);
            if isfield(e, 'ewl') && ~isempty(e.ewl)
                EW(ic, is, k) = norm(e.ewl);
            end
            kk = e.t >= 1 & e.t <= 10;
            if sum(kk) >= 4
                tt = e.t(kk).';
                B = [ones(numel(tt), 1), tt, tt.^2/2]\(e.ev(2*j + (1:2), kk).');
                V0(ic, is, k) = norm(B(2, :));
            end
            if k == 1 && isfield(e, 'e1w') && ~isempty(e.e1w) && ~isempty(e.dn0)
                X(ic, is, :) = [e.e1w(1), e.e1w(2), sqrt(mean(e.dn0))];
            end
        end
        if ~ok
            continue;
        end
        for q = 1:2
            if ~(T(1, q) >= H && T(2, q) >= H)
                LR(ic, is, q) = log(max(L(1, q), 1)/max(L(2, q), 1));
            end
        end
    end
end
fprintf('AB diagnosis: where E1h''s gust measurement helps or hurts (lr = log L*(E1h) / L*(E1h-no-gust)); seeds %d-%d\n', ...
    seeds(1), seeds(end));
fprintf('per cell (medians): sigma | tau [s] | s_meas [m/s^2] | lr W20, W50 | |w err| at loss E1h, no-gust [m/s] | |v0| E1h, no-gust [m/s]\n');
for ic = 1:nc
    c = cells(ic);
    m = @(A) nmed(reshape(A(ic, :, :), ns, []));
    x = m(X);
    l = m(LR);
    w = m(EW);
    v = m(V0);
    fprintf('  %-8s %-11s %.3f | %5.1f | %.2f | %+.2f, %+.2f | %.2f, %.2f | %.2f, %.2f\n', c.wind, c.model, x, l, w, v);
end
xn = {'sigma', 'tau', 's_meas'};
for q = 1:2
    lr = reshape(LR(:, :, q), [], 1);
    fprintf('W %d m, pooled over the cells (%d pairs): median lr %+.2f\n', Wv(q), sum(isfinite(lr)), nmed(lr));
    for a = 1:3
        x = log(reshape(X(:, :, a), [], 1));
        k = isfinite(x) & isfinite(lr);
        fprintf('  Spearman(lr, log %s) = %+.2f (n %d); lr by quintile of %s:', xn{a}, spear(x(k), lr(k)), sum(k), xn{a});
        ed = qtl(x(k), [0 0.2 0.4 0.6 0.8 1]);
        xk = x(k);
        lk = lr(k);
        for b = 1:5
            kb = xk >= ed(b) & (xk < ed(b + 1) | (b == 5 & xk <= ed(b + 1)));
            if sum(kb) >= 5
                [~, ~, hl, ci] = wsr_hl(lk(kb).');
                fprintf(' [%.3g-%.3g] %.2f (%.2f, %.2f)', exp(ed(b)), exp(ed(b + 1)), exp(hl), exp(ci(1)), exp(ci(2)));
            end
        end
        fprintf('\n');
    end
end
S = struct('X', X, 'LR', LR, 'EW', EW, 'V0', V0);
end

function r = spear(x, y)
% Spearman rank correlation (average ranks for ties).
r = corr_(rk(x), rk(y));
end

function r = rk(x)
[~, i] = sort(x(:));
r = zeros(numel(x), 1);
r(i) = 1:numel(x);
[u, ~, j] = unique(x(:));
for k = 1:numel(u)
    t = j == k;
    if sum(t) > 1
        r(t) = mean(r(t));
    end
end
end

function c = corr_(a, b)
a = a - mean(a);
b = b - mean(b);
c = sum(a.*b)/sqrt(sum(a.^2)*sum(b.^2));
end

function v = qtl(x, p)
x = sort(x(:));
n = numel(x);
v = zeros(size(p));
for i = 1:numel(p)
    h = (n - 1)*p(i) + 1;
    lo = floor(h);
    hi = min(lo + 1, n);
    v(i) = x(lo) + (h - lo)*(x(hi) - x(lo));
end
end

function m = nmed(A)
% Column medians ignoring NaN.
m = NaN(1, size(A, 2));
for j = 1:size(A, 2)
    x = A(isfinite(A(:, j)), j);
    if ~isempty(x)
        m(j) = median(x);
    end
end
end

function [T, D] = t_eps(t, d, e, epsm, H, td)
% As G3F_SUMMARY: first crossing of eps (linear interpolation), censored at H; a divergence ends the branch.
t = [0, t];
d = [0, d];
e = [0, e];
T = NaN(1, numel(epsm));
D = NaN(1, numel(epsm));
for q = 1:numel(epsm)
    j = find(e > epsm(q), 1);
    if isempty(j) && isfinite(td)
        T(q) = max(td, 0);
        D(q) = d(find(isfinite(d) & t <= max(td, 0), 1, 'last'));
    elseif isempty(j)
        T(q) = H;
        D(q) = d(find(isfinite(d), 1, 'last'));
    else
        a = (epsm(q) - e(j - 1))/(e(j) - e(j - 1));
        T(q) = t(j - 1) + a*(t(j) - t(j - 1));
        D(q) = d(j - 1) + a*(d(j) - d(j - 1));
    end
end
end
