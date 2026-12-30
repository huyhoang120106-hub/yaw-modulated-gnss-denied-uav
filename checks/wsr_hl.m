function [p, n, hl, ci] = wsr_hl(d)
%WSR_HL Wilcoxon signed-rank test (two-sided) with Hodges-Lehmann estimate and 95 % CI (as the
%   local WSR of check_r0 / check_e1 / check_e2).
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
