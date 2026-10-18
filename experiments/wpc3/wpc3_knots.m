function [k, info] = wpc3_knots(tau, kreq, knots, step, kmin)
%WPC3_KNOTS Smallest piecewise-linear k(tau) above kreq (minimum sum of knot values).
%   [k, info] = WPC3_KNOTS(tau, kreq, knots, step, kmin): tau (1 x n) points,
%   kreq (1 x n) required values, knots (1 x m) knot positions covering tau.
%   Minimizes sum(k) subject to interp1(knots, k, tau) >= kreq and k >= kmin, on
%   the grid kmin:step:..., exactly, by dynamic programming over the knots (the
%   constraints of one segment involve only its two knot values). Values are
%   rounded up to the grid (kreq is raised by 1e-9 relative first), so the
%   result is feasible. info.kfun(t) evaluates
%   k at any t; info.slack = min over tau of k(tau) - kreq(tau).
kreq = max(kreq, kmin)*(1 + 1e-9);   % margin: the covering seed stays covered after rounding
v = kmin:step:(ceil(max(kreq)/step)*step + step);
v = v(:);
M = numel(v);
m = numel(knots);
cost = inf(M, 1);
at = abs(tau - knots(1)) < 1e-9;
ok0 = true(M, 1);
if any(at)
    ok0 = v >= max(kreq(at)) - 1e-12;
end
cost(ok0) = v(ok0);
back = zeros(M, m);
for j = 1:m - 1
    in = tau >= knots(j) - 1e-9 & tau <= knots(j + 1) + 1e-9;
    lam = (tau(in) - knots(j))/(knots(j + 1) - knots(j));
    c = kreq(in);
    feas = true(M, M);               % rows: knot j value, columns: knot j+1 value
    for i = 1:numel(lam)
        feas = feas & ((1 - lam(i))*v + lam(i)*v.' >= c(i) - 1e-12);
    end
    C = repmat(cost, 1, M);
    C(~feas) = inf;
    [best, arg] = min(C, [], 1);
    cost = best(:) + v;
    back(:, j + 1) = arg(:);
end
[~, b] = min(cost);
idx = zeros(1, m);
idx(m) = b;
for j = m:-1:2
    idx(j - 1) = back(idx(j), j);
end
k = v(idx).';
info.kfun = @(t) interp1(knots, k, min(max(t, knots(1)), knots(end)), 'linear');
info.slack = min(info.kfun(tau) - kreq);
info.sum = sum(k);
end
