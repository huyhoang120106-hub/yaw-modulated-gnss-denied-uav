function [r, conf] = wpt2_rank(n, p, level)
%WPT2_RANK Order statistic that is a one-sided upper confidence bound of a quantile.
%   [r, conf] = WPT2_RANK(n, p, level): the smallest rank r with
%   P(Binomial(n, p) <= r - 1) >= level, so that the r-th smallest of n iid values
%   is >= their p-quantile with probability conf >= level (distribution-free).
%   Error if no rank <= n reaches the level.
k = 0:n;
lpmf = gammaln(n + 1) - gammaln(k + 1) - gammaln(n - k + 1) + k*log(p) + (n - k)*log1p(-p);
cdf = cumsum(exp(lpmf));            % cdf(j) = P(Binomial <= j - 1)
r = find(cdf(1:n) >= level, 1, 'first');
if isempty(r)
    error('wpt2_rank:n', 'No order statistic of %d values reaches the level.', n);
end
conf = cdf(r);
end
