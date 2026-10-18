function ci = wpc2_cp(x, n, alpha)
%WPC2_CP Clopper-Pearson interval for x successes in n trials, level 1 - alpha.
%   ci = WPC2_CP(x, n, alpha) = [lo, hi], from the beta quantiles (BETAINC, by
%   bisection; no toolbox).
if nargin < 3
    alpha = 0.05;
end
lo = 0;
hi = 1;
if x > 0
    lo = bq(alpha/2, x, n - x + 1);
end
if x < n
    hi = bq(1 - alpha/2, x + 1, n - x);
end
ci = [lo, hi];
end

function q = bq(pr, a, b)
% Beta(a, b) quantile pr by bisection on the regularized incomplete beta.
l = 0;
u = 1;
for i = 1:100
    m = (l + u)/2;
    if betainc(m, a, b) < pr
        l = m;
    else
        u = m;
    end
end
q = (l + u)/2;
end
