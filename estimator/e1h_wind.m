function [sig, T, info] = e1h_wind(tj, U, F, V, g)
%E1H_WIND Estimator E1h (stage O2, analysis/staged/env/O2_criteria.md): the wind model the filter needs,
%   measured in the GNSS phase. Same fix samples and air-velocity fluctuation as E1G_GUST (tj fix times,
%   U GNSS velocity in the body frame, F drag specific force block means minus the bias estimate, V
%   the mean air velocity; g.D1 / g.D2 the calibrated drag form when present), but the measured wind
%   series w = U - v_a is NOT detrended. Its half structure function D(tau) = E[(w(t + tau) - w(t))^2] / 2
%   (averaged over the two axes) at the lags g.sf_lag_s (s; those up to the window length / g.sf_nwin
%   only) is fitted by the Gauss-Markov form D = sig^2 (1 - exp(-tau / T)) + s_n^2 (s_n: the white
%   measurement noise of w), sig^2, s_n^2 >= 0, T on the grid g.sf_T, least squares relative to D.
%   sig [m/s] and T [s] set the gust state (Gauss-Markov) of the filter. NaN with info.ab true:
%   abstained (|V_x| < g.V_min, as E1G_GUST); NaN with info.ab false: fewer than g.n_min fixes or fewer
%   than 3 lags.
sig = NaN;
T = NaN;
info = struct('ab', false, 'sn', NaN, 'rms', NaN, 'D', [], 'tau', []);
if abs(V(1)) < g.V_min
    info.ab = true;
    return;
end
n = numel(tj);
if n < g.n_min
    return;
end
nV = norm(V);
J = nV*eye(2) + V*V.'/nV;
Fm = F - mean(F, 2);
if isfield(g, 'D1') && ~isempty(g.D1)
    dV = g.D1*V + nV*(g.D2*V);
    K = (mean(F(1, :))/(-dV(1)))*(g.D1 + g.D2*J);
    va = -(K\Fm);
else
    mx = -mean(F(1, :))/(nV*V(1));
    M = diag([mx, mx*g.an]);
    va = -(J\(M\Fm));
end
w = U - va;
h = median(diff(tj));
L = unique(round(g.sf_lag_s/h));
L = L(L >= 1 & L*h <= (tj(end) - tj(1))/g.sf_nwin);
if numel(L) < 3
    return;
end
D = zeros(numel(L), 1);
tau = zeros(numel(L), 1);
for i = 1:numel(L)
    l = L(i);
    dt_l = tj(1 + l:end) - tj(1:end - l);
    k = abs(dt_l - l*h) < h/2;      % pairs exactly l fixes apart in time (no gap)
    d = w(:, 1 + l:end) - w(:, 1:end - l);
    d = d(:, k);
    D(i) = mean(d(:).^2)/2;         % per axis: E[(w(t + tau) - w(t))^2] / 2 averaged over the axes
    tau(i) = l*h;
end
best = Inf;
for Tg = g.sf_T
    A = [1 - exp(-tau/Tg), ones(numel(tau), 1)]./D;   % D = a (1 - e^(-tau / T)) + b, relative residual
    c = nnls2(A, ones(numel(tau), 1));
    r = norm(A*c - 1);
    if r < best
        best = r;
        cb = c;
        T = Tg;
    end
end
sig = sqrt(cb(1));                  % a = sig^2 (per-axis increments over 2: D -> sig^2 at long lags)
info.sn = sqrt(cb(2));
info.rms = best/sqrt(numel(tau));
info.D = D;
info.tau = tau;
end

function c = nnls2(A, y)
% Non-negative least squares with two unknowns (closed form: the unconstrained solution, else the
% better of the two one-variable fits).
c = A\y;
if all(c >= 0)
    return;
end
c1 = [max((A(:, 1).'*y)/(A(:, 1).'*A(:, 1)), 0); 0];
c2 = [0; max((A(:, 2).'*y)/(A(:, 2).'*A(:, 2)), 0)];
if norm(A*c1 - y) <= norm(A*c2 - y)
    c = c1;
else
    c = c2;
end
end
