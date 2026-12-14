function M = a3_model(P, post)
%A3_MODEL Linearised 3D INS + drag + Dryden model (stage B3b; 3D form of A1B_MODEL, mixed law).
%   M = A3_MODEL(P, post): discrete model at step P.dt for straight level flight at ground
%   velocity P.v0 (3x1 NED) in mean wind P.wbar (3x1, horizontal) with heading P.psi; drag
%   law D1 v + D2 |v| v (P.D1, P.D2 3x3 diagonal, body). Horizontal body specific force =
%   drag / m (model, measured by the accelerometer x, y); vertical body specific force = the
%   accelerometer z (input), so thrust changes enter through the measured z specific force.
%   States (35): p 1:3, v 4:6, attitude error th 7:9 (NED, R = (I + [th]x) R0), b_a 10:12,
%   thermal rate c 13:15 (b_a' = c after t_loss), b_g 16:18, Dryden gust 19:23 (u 1, v 2, w 2; mean-wind
%   frame), mean wind 24:25 (N, E), delta D1 26:28, delta D2 29:31, GNSS error 32:34, baro
%   bias 35. Measurements: accelerometer x, y (Ha, Ra), heading (Hh, Rh), GNSS (Hg, Rg),
%   barometer height (Hb, Rb). P fields: g, m, D1, D2, v0, wbar, psi, sigma (gust sigma_u),
%   rw (sigma_w / sigma_u), Lu, Lv, Lw, V_min, V_gust (optional), acc_nd, gyro_nd, q_bg,
%   gm_sigma (3x1), gm_tau, gnss_white (3x1), baro_sigma, head_sigma, dt; flags gust_off,
%   imu_off; post = true after t_loss (thermal accelerometer ramp b_a' = c active).
n = 35;
va = P.v0 - P.wbar;
[R0, ~, fb0] = a3_trim(P.D1, P.D2, P.m, P.g, va, P.psi);
vb = R0.'*va;
s = norm(vb);
Ab = -(P.D1 + P.D2*(s*eye(3) + (vb*vb.')/max(s, eps)));
F1 = -diag(vb);
F2 = -s*diag(vb);
Pxy = [1 0 0; 0 1 0];
Sxy = Pxy.'*Pxy;
Vx = skew(va);
Rw = dryden3_frame(P.wbar);
V = max(norm(va), P.V_min);
if isfield(P, 'V_gust') && ~isempty(P.V_gust)
    V = P.V_gust;
end
wd = struct('sigma_u', max(P.sigma, eps), 'sigma_v', max(P.sigma, eps), 'sigma_w', max(P.sigma*P.rw, eps), ...
    'L_u', P.Lu, 'L_v', P.Lv, 'L_w', P.Lw);
[Ag, Qg, Cg] = gust3(wd, V);
W = [Rw*Cg, [eye(2); 0 0]];             % wind deviation (NED) per [gust; mean wind]
% body airspeed deviation: dvb = R0' (dv - W dw) + R0' [va]x th
Gv = R0.';
Gth = R0.'*Vx;
Gw = -R0.'*W;
% body specific force deviation (x, y from the drag model; z from the input)
F = zeros(n);
F(1:3, 4:6) = eye(3);
F(4:6, 4:6) = R0*Sxy*Ab*Gv/P.m;
F(4:6, 7:9) = -skew(R0*fb0) + R0*Sxy*Ab*Gth/P.m;
F(4:6, 19:25) = R0*Sxy*Ab*Gw/P.m;
F(4:6, 26:28) = R0*Sxy*F1/P.m;
F(4:6, 29:31) = R0*Sxy*F2/P.m;
F(4:6, 12) = -R0(:, 3);                 % vertical accelerometer bias in the z input
F(7:9, 16:18) = -R0;
if post
    F(10:12, 13:15) = eye(3);           % thermal accelerometer ramp after t_loss (2D convention)
end
F(19:23, 19:23) = Ag;
F(32:34, 32:34) = -eye(3)/P.gm_tau;
Qc = zeros(n);
Qc(4:6, 4:6) = P.acc_nd^2*(R0(:, 3)*R0(:, 3).')*(1 - P.imu_off);
Qc(7:9, 7:9) = P.gyro_nd^2*eye(3)*(1 - P.imu_off);
Qc(16:18, 16:18) = P.q_bg^2*eye(3)*(1 - P.imu_off);
Qc(19:23, 19:23) = Qg*(1 - P.gust_off);
Qc(32:34, 32:34) = diag(2*P.gm_sigma(:).^2/P.gm_tau);
Mx = expm([-F, Qc; zeros(n), F.']*P.dt);
M.Phi = Mx(n + 1:end, n + 1:end).';
M.Qd = M.Phi*Mx(1:n, n + 1:end);
M.Qd = (M.Qd + M.Qd.')/2;
M.Ha = zeros(2, n);
M.Ha(:, 4:6) = Pxy*Ab*Gv/P.m;
M.Ha(:, 7:9) = Pxy*Ab*Gth/P.m;
M.Ha(:, 19:25) = Pxy*Ab*Gw/P.m;
M.Ha(:, 26:28) = Pxy*F1/P.m;
M.Ha(:, 29:31) = Pxy*F2/P.m;
M.Ha(:, 10:11) = eye(2);
M.Ra = (P.acc_nd^2/P.dt*(1 - P.imu_off) + 1e-12)*eye(2);
% heading psi = atan2(R21, R11) of (I + [th]x) R0: gradient by central differences
M.Hh = zeros(1, n);
for j = 1:3
    e = zeros(3, 1);
    e(j) = 1e-6;
    Rp = (eye(3) + skew(e))*R0;
    Rm = (eye(3) - skew(e))*R0;
    M.Hh(6 + j) = wrapd(atan2(Rp(2, 1), Rp(1, 1)) - atan2(Rm(2, 1), Rm(1, 1)))/2e-6;
end
M.Rh = P.head_sigma^2;
M.Hg = zeros(3, n);
M.Hg(:, 1:3) = eye(3);
M.Hg(:, 32:34) = eye(3);
M.Rg = diag(P.gnss_white(:).^2);
M.Hb = zeros(1, n);
M.Hb(3) = -1;
M.Hb(35) = 1;
M.Rb = P.baro_sigma^2;
M.n = n;
M.R0 = R0;
M.fb0 = fb0;
M.Cg = Cg;
M.Rw = Rw;
M.W = W;
end

function S = skew(a)
S = [0, -a(3), a(2); a(3), 0, -a(1); -a(2), a(1), 0];
end

function d = wrapd(d)
d = mod(d + pi, 2*pi) - pi;
end

function [A, Q, C] = gust3(wd, V)
% 3-axis Dryden shaping filters (as DRYDEN3_DISC) in continuous time at convection speed V.
sig = [wd.sigma_u, wd.sigma_v, wd.sigma_w];
Ls = [wd.L_u, wd.L_v, wd.L_w];
A = zeros(5);
Q = zeros(5);
C = zeros(3, 5);
k = 0;
for a = 1:3
    T = Ls(a)/V;
    if a == 1
        Aa = -1/T;
        B = 1;
        Ca = 1;
    else
        Aa = [0, 1; -1/T^2, -2/T];
        B = [0; 1];
        Ca = [1/T^2, sqrt(3)/T];
    end
    m = numel(B);
    Pz = reshape(-(kron(eye(m), Aa) + kron(Aa, eye(m)))\reshape(B*B.', [], 1), m, m);
    qv = sig(a)^2/(Ca*Pz*Ca.');
    ix = k + (1:m);
    A(ix, ix) = Aa;
    Q(ix, ix) = qv*(B*B.');
    C(a, ix) = Ca;
    k = k + m;
end
end
