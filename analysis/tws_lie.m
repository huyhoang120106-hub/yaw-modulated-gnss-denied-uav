function L = tws_lie(p, t, cs, wind_model, mag, wd0)
%TWS_LIE Lie-derivative observability matrix of the TWS model at hover, any order.
%   L = TWS_LIE(p, t, cs, wind_model, mag, wd0), t = TWS_PARAMS(p), cs one of
%   t.cases, wind_model 'const' | 'ramp', mag 'none' | 'hanoi' | '60', wd0
%   the wind rate at the point (3x1, used for 'ramp'). The drag model is the
%   one in p.drag.
%   Point: the hover trim of OBS_HOVER_POINT (ground velocity 0) with the
%   inputs held constant, as OBS_SYMBOLIC:
%     gyro    b_g + [0; 0; t.lie_yaw_rate] (yaw about the thrust axis) when
%             cs.sweep, else b_g;
%     thrust  T_trim (1 + t.mod_a s) when cs.modulated, with the known
%             exosystem s' = Om c, c' = -Om s, Om = 2 pi t.mod_f, at
%             (s, c) = (sin, cos)(t.mod_phase); else T_trim.
%   Block k of O is d/dx0 of the k-th Taylor coefficient of y(t) = h(x(t)),
%   x(0) = x0, which equals d(L_f^k h)/dx (x0) / k!, so [O_0; ...; O_K] has
%   the row space of [H0; H1; ...; HK] (OBS_SYMBOLIC stops at K = 2).
%   The coefficients are exact derivatives (Taylor-mode automatic
%   differentiation of the flow: truncated power series in t whose entries
%   carry their gradient in x0), not finite differences. Rotation in its
%   polynomial form, as OBS_MODEL_PARAMS(p, true). Outputs as TWS_GRAMIAN:
%   accelerometer, barometer, q'q, magnetometer unless mag is 'none'.
%   Rows below t.lie_row_tol times the largest row are roundoff of rows that
%   are zero (the derivatives of q'q) and are dropped; the others are scaled
%   to unit norm; rank = singular values above t.lie_rank_tol times the largest.
%
%   L.O       stacked matrix (unknown states only; the exosystem is known)
%   L.ranks   rank of [O_0; ...; O_k], k = 0..K
%   L.rank, L.sv, L.null (orthonormal columns), L.x0, L.names, L.T0
K = t.lie_order;
hp = obs_hover_point(p);
mdl = obs_model_params(p);
names = tws_state_names(wind_model);
nu = numel(names);
x0 = hp.x0;
if nu > 19
    x0 = [x0; wd0(:)];
end
xa = x0;
if cs.modulated
    xa = [xa; sin(t.mod_phase); cos(t.mod_phase)];
end
n = numel(xa);
om = hp.x0(14:16);
if cs.sweep
    om = om + [0; 0; t.lie_yaw_rate];
end
c.K = K;
c.n = n;
c.nu = nu;
c.mdl = mdl;
c.T0 = hp.T;
c.om = om;
c.modulated = cs.modulated;
c.a = t.mod_a;
c.Om = 2*pi*t.mod_f;
c.mag = ~strcmp(mag, 'none');
if c.mag
    c.B = tws_mag(t, mag);
end

X = zeros(K+1, n+1, n);
for i = 1:n
    X(1, 1, i) = xa(i);
    X(1, 1+i, i) = 1;
end
for k = 1:K
    F = model(X, c);
    X(k+1, :, :) = F(k, :, :)/k;
end
[~, Y] = model(X, c);
ny = size(Y, 3);
O = zeros((K+1)*ny, nu);
for k = 0:K
    O(k*ny + (1:ny), :) = reshape(Y(k+1, 1 + (1:nu), :), nu, ny).';
end

L.ranks = zeros(1, K+1);
for k = 0:K
    L.ranks(k+1) = rank_of(O(1:(k+1)*ny, :), t);
end
[L.rank, L.sv, V] = rank_of(O, t);
L.null = V(:, L.rank+1:end);
L.O = O;
L.x0 = x0;
L.names = names;
L.T0 = hp.T;
end

function [r, sv, V] = rank_of(O, t)
nr = sqrt(sum(O.^2, 2));
keep = nr > t.lie_row_tol*max(nr);
On = O(keep, :)./nr(keep);
[~, S, V] = svd(On);
sv = diag(S);
r = sum(sv > t.lie_rank_tol*sv(1));
end

function [F, Y] = model(X, c)
% State derivative and outputs on truncated series (TD arrays (K+1) x (n+1)).
s = @(i) X(:, :, i);
e = zeros(c.K+1, c.n+1);
e(1, 1) = 1;
p = {s(1), s(2), s(3)};
v = {s(4), s(5), s(6)};
qw = s(7); qx = s(8); qy = s(9); qz = s(10);
ba = {s(11), s(12), s(13)};
bg = {s(14), s(15), s(16)};
w = {s(17), s(18), s(19)};
mdl = c.mdl;
if c.modulated
    sx = s(c.n - 1);
    cx = s(c.n);
    T = c.T0*(e + c.a*sx);
else
    T = c.T0*e;
end
ww = td_mul(qw, qw); xx = td_mul(qx, qx); yy = td_mul(qy, qy); zz = td_mul(qz, qz);
xy = td_mul(qx, qy); xz = td_mul(qx, qz); yz = td_mul(qy, qz);
wx = td_mul(qw, qx); wy = td_mul(qw, qy); wz = td_mul(qw, qz);
R = {ww + xx - yy - zz, 2*(xy - wz), 2*(xz + wy);
     2*(xy + wz), ww - xx + yy - zz, 2*(yz - wx);
     2*(xz - wy), 2*(yz + wx), ww - xx - yy + zz};
dv = {v{1} - w{1}, v{2} - w{2}, v{3} - w{3}};
sp = td_sqrt(td_mul(dv{1}, dv{1}) + td_mul(dv{2}, dv{2}) + td_mul(dv{3}, dv{3}));
vr = cell(1, 3);
svr = cell(1, 3);
for k = 1:3
    vr{k} = td_mul(R{1, k}, dv{1}) + td_mul(R{2, k}, dv{2}) + td_mul(R{3, k}, dv{3});
    svr{k} = td_mul(sp, vr{k});
end
fd = cell(1, 3);
for k = 1:3
    fd{k} = -mdl.d0(k)*e;
    for j = 1:3
        fd{k} = fd{k} - mdl.D1(k, j)*vr{j} - mdl.D2(k, j)*svr{j};
    end
end
vdot = cell(1, 3);
for k = 1:3
    Rfd = td_mul(R{k, 1}, fd{1}) + td_mul(R{k, 2}, fd{2}) + td_mul(R{k, 3}, fd{3});
    vdot{k} = (Rfd - td_mul(T, R{k, 3}))/mdl.m;
end
vdot{3} = vdot{3} + mdl.g*e;
wq = {c.om(1)*e - bg{1}, c.om(2)*e - bg{2}, c.om(3)*e - bg{3}};
qdot = {-(td_mul(qx, wq{1}) + td_mul(qy, wq{2}) + td_mul(qz, wq{3}))/2, ...
        (td_mul(qw, wq{1}) + td_mul(qy, wq{3}) - td_mul(qz, wq{2}))/2, ...
        (td_mul(qw, wq{2}) + td_mul(qz, wq{1}) - td_mul(qx, wq{3}))/2, ...
        (td_mul(qw, wq{3}) + td_mul(qx, wq{2}) - td_mul(qy, wq{1}))/2};
F = zeros(size(X));
F(:, :, 1:3) = cat(3, v{:});
F(:, :, 4:6) = cat(3, vdot{:});
F(:, :, 7:10) = cat(3, qdot{:});
if c.nu > 19
    F(:, :, 17:19) = X(:, :, 20:22);
end
if c.modulated
    F(:, :, c.n - 1) = c.Om*cx;
    F(:, :, c.n) = -c.Om*sx;
end
if nargout > 1
    acc = {fd{1}/mdl.m + ba{1}, fd{2}/mdl.m + ba{2}, (fd{3} - T)/mdl.m + ba{3}};
    Y = cat(3, acc{:}, -p{3}, ww + xx + yy + zz);
    if c.mag
        for k = 1:3
            Y = cat(3, Y, c.B(1)*R{1, k} + c.B(2)*R{2, k} + c.B(3)*R{3, k});
        end
    end
end
end

function r = td_mul(a, b)
% Product of truncated series with gradients: Cauchy product in t, product
% rule in x0. Column 1 value, columns 2:end gradient.
K1 = size(a, 1);
Ta = toeplitz(a(:, 1), [a(1, 1), zeros(1, K1-1)]);
Tb = toeplitz(b(:, 1), [b(1, 1), zeros(1, K1-1)]);
r = [Ta*b(:, 1), Ta*b(:, 2:end) + Tb*a(:, 2:end)];
end

function s = td_sqrt(u)
% Square root of a truncated series: u = s*s solved order by order.
K1 = size(u, 1);
s = zeros(size(u));
s0 = sqrt(u(1, 1));
s(1, 1) = s0;
s(1, 2:end) = u(1, 2:end)/(2*s0);
for k = 2:K1
    acc = u(k, :);
    for i = 2:k-1
        j = k + 1 - i;
        acc(1) = acc(1) - s(i, 1)*s(j, 1);
        acc(2:end) = acc(2:end) - (s(i, 1)*s(j, 2:end) + s(j, 1)*s(i, 2:end));
    end
    sv = acc(1)/(2*s0);
    s(k, 1) = sv;
    s(k, 2:end) = (acc(2:end) - 2*s(1, 2:end)*sv)/(2*s0);
end
end
