function [s, ab, info] = g1_stat(tr, k, g)
%G1_STAT Stage G1 (analysis/staged/env/G1_criteria.md): horizontal gust intensity from the GNSS phase,
%   with the GNSS velocity as the reference for the vehicle's own motion (not E0's velocity) and the
%   white noise of both sides removed by autocovariance extrapolation (no noise level assumed).
%   tr: ENV_TRAIN_SAMPLE log with the stage G1 rows (22 x N): rows 2:3 E0 air velocity (body), 14:15
%   accelerometer, 16:17 E0's b_a, 20:21 GNSS velocity (NED, NaN between fixes), 22 E0's heading.
%   k: logical 1 x N, the window. g: struct
%     an     D2_yy / D2_xx (airframe anisotropy, CB)
%     V_min  [m/s] abstain when |V_x| < V_min (too little air flow along body x)
%     h      [s] half block: the accelerometer is averaged over [t_j - h, t_j + h) around each fix
%     n_min  minimum number of fixes in the window
%   Per fix j (time t_j), body frame:
%     u_j  = R(psi_hat_j)' v_GNSS,j                         ground velocity
%     f_j  = block mean of (acc - b_a_hat)                  drag specific force
%     drag f = -M |v| v,  M = diag(m_x, an m_x),  m_x = -mean f_x / (|V| V_x),  V = mean E0 air velocity
%     v_a' = -J^-1 M^-1 f',  J = |V| I + V V' / |V|        air-velocity fluctuation (linearised)
%     g'   = u' - v_a'                                      gust (prime: least-squares line removed)
%     per axis C_l = lag-l autocovariance over the fixes; signal variance 2 C_1 - C_2 (white noise of
%     the GNSS velocity and of the block-averaged accelerometer, motor vibration included, has none
%     at lags 1 and 2; linear extrapolation of the autocovariance to lag 0)
%     s = sqrt(max(((2 C_1 - C_2)_x + (2 C_1 - C_2)_y) / 2, 0))
%   ab = true: abstained (s = NaN). info: n fixes, V, m_x, the per-axis variances.
s = NaN;
ab = false;
info = struct('n', 0, 'V', [NaN; NaN], 'mx', NaN, 'sig2', [NaN; NaN]);
t = tr(1, :);
V = mean(tr(2:3, k), 2);
info.V = V;
if abs(V(1)) < g.V_min
    ab = true;
    return;
end
kf = find(k & isfinite(tr(20, :)));
tk = t(k);
kf = kf(t(kf) - g.h >= tk(1) & t(kf) + g.h <= tk(end));
nf = numel(kf);
info.n = nf;
if nf < g.n_min
    return;
end
F = tr(14:15, :) - tr(16:17, :);
fb = zeros(2, nf);
u = zeros(2, nf);
for j = 1:nf
    b = t >= t(kf(j)) - g.h & t < t(kf(j)) + g.h;
    fb(:, j) = mean(F(:, b), 2);
    u(:, j) = rot2d(tr(22, kf(j))).'*tr(20:21, kf(j));
end
tj = t(kf);
nV = norm(V);
mx = -mean(fb(1, :))/(nV*V(1));
info.mx = mx;
M = diag([mx, mx*g.an]);
J = nV*eye(2) + V*V.'/nV;
fp = [detr(tj, fb(1, :)); detr(tj, fb(2, :))];
va = -(J\(M\fp));
up = [detr(tj, u(1, :)); detr(tj, u(2, :))];
gp = up - va;
sig2 = zeros(2, 1);
for i = 1:2
    sig2(i) = 2*acv(gp(i, :), 1) - acv(gp(i, :), 2);
end
info.sig2 = sig2;
s = sqrt(max(sum(sig2)/2, 0));
end

function y = detr(t, x)
% Remove the least-squares line (row out).
A = [ones(numel(t), 1), (t(:) - mean(t))];
y = (x(:) - A*(A\x(:))).';
end

function c = acv(x, l)
% Lag-l autocovariance of a zero-mean row (biased, divided by the length).
n = numel(x);
c = sum(x(1:n - l).*x(1 + l:n))/n;
end
