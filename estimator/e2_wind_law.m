function [law, info] = e2_wind_law(t, W, g)
%E2_WIND_LAW Estimator E2 (PLAN_v5; analysis/staged/env/S3_criteria.md): the law by which today's wind changes,
%   identified from the filter's OWN wind estimates in the GNSS phase (no truth).
%   [law, info] = E2_WIND_LAW(t, W, g): t (1 x n) sample times [s] (about 1 Hz, gaps allowed: GNSS outages are
%   not sampled), W (2 x n) the filter's wind estimate (mean + gust state) at those times. The half structure
%   function D(tau) = E[(w(t + tau) - w(t))^2] / 2, averaged over the two axes, is formed from the pairs whose
%   time difference rounds to each lag of g.e2_lags (s; a lag needs at least g.e2_npair pairs) and fitted by
%       D(tau) = sig^2 (1 - exp(-tau / T)) + q^2 tau / 2 + s_n^2,     sig^2, q^2, s_n^2 >= 0,
%   T on the grid g.sf_T, non-negative least squares relative to D (every lag counts alike). The two terms map
%   onto the filter's two wind slots: the gust state (Gauss-Markov, sig, T) and the mean wind (random walk of
%   intensity q, m/s/sqrt(s)). s_n^2 is the estimate's own white scatter (not used by the filter).
%   law = struct(sig, T, q, sn); empty with info.ok false when fewer than 3 lags qualify.
law = [];
info = struct('ok', false, 'tau', [], 'D', [], 'res', NaN);
if numel(t) < 3
    return;
end
k = round(t(:).' - t(1));
[k, iu] = unique(k, 'first');      % the first sample of a second, on MATLAB and Octave alike
W = W(:, iu);
n = k(end) + 1;
G = NaN(2, n);
G(:, k + 1) = W;
tau = [];
D = [];
for L = g.e2_lags(:).'
    if L >= n
        break;
    end
    d = G(:, 1 + L:end) - G(:, 1:end - L);
    ok = all(isfinite(d), 1);
    if sum(ok) >= g.e2_npair
        tau(end + 1) = L; %#ok<AGROW>
        D(end + 1) = mean(sum(d(:, ok).^2, 1))/4; %#ok<AGROW>   % half SF, averaged over the two axes
    end
end
if numel(tau) < 3
    return;
end
D = max(D, 1e-9);
best = Inf;
for T = g.sf_T(:).'
    A = [1 - exp(-tau(:)/T), tau(:)/2, ones(numel(tau), 1)]./D(:);
    x = lsqnonneg(A, ones(numel(tau), 1));
    r = norm(A*x - 1);
    if r < best
        best = r;
        law = struct('sig', sqrt(x(1)), 'T', T, 'q', sqrt(x(2)), 'sn', sqrt(x(3)));
    end
end
info = struct('ok', true, 'tau', tau, 'D', D, 'res', best);
end
