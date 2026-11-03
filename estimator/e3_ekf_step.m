function [x, P] = e3_ekf_step(x, P, gyro, acc, head, zb, zg, em)
%E3_EKF_STEP One step of E0-3D (stage B3b, E3_INDEX): error-state EKF with the E0 structure.
%   [x, P] = E3_EKF_STEP(x, P, gyro, acc, head, zb, zg, em): gyro, acc (3x1 body), head (heading
%   [rad]), zb (barometer height [m] or []), zg (GNSS position 3x1 NED or []).
%   Process: attitude from the gyro (z scale s, x / y response c to the z rate, bias b_g);
%   horizontal body specific force = drag model / m (E0's D2 x kd, airspeed against mean wind +
%   gust); vertical body specific force = accelerometer z - b_az; v' = g e3 + R f.
%   Measurements: accelerometer x, y = drag / m + b_a + S_a (drag / m); heading; barometer
%   -p_z + b_baro; GNSS p + beta. Consider states (kd, S_a, S_g): no gain (Joseph form).
ix = em.ix;
n = ix.n;
dt = em.dt;
g = em.g;
m = em.m;
[F, a, om] = e3_dyn(x, gyro, acc, em);
r = x(ix.nrest);
wg = r(9:11); bt = r(12:14);
q = x(ix.nq);
R = quat2rot_hamilton(q);
tw = [em.tau_h; em.tau_h; em.tau_v];
F(ix.wg, ix.wg) = -diag(1./tw);
F(ix.beta, ix.beta) = -eye(3)/em.beta_tau;
Phi = eye(n) + F*dt;
ag = exp(-dt./tw);
sw = [em.sig_h; em.sig_h; em.sig_v];
ab = exp(-dt/em.beta_tau);
qd = zeros(n, 1);
qd(ix.v) = em.q_v^2*dt;
qd(ix.th) = em.gyro_nd^2*dt;
qd(ix.ba) = em.q_ba^2*dt;
qd(ix.bg) = em.q_bg^2*dt;
qd(ix.wbar) = em.q_wbar^2*dt;
qd(ix.wg) = sw.^2.*(1 - ag.^2);
qd(ix.beta) = em.beta_sig.^2*(1 - ab^2);
Q = diag(qd);
Q(ix.v, ix.v) = Q(ix.v, ix.v) + em.acc_nd^2*dt*(R(:, 3)*R(:, 3).');
% nominal propagation
x(ix.np) = x(ix.np) + x(ix.nv)*dt + 0.5*a*dt^2;
x(ix.nv) = x(ix.nv) + a*dt;
x(ix.nq) = qmul(q, qexp(om*dt));
x(ix.nrest(9:11)) = ag.*wg;
x(ix.nrest(12:14)) = ab*bt;
P = Phi*P*Phi.' + Q;
% measurements at the prediction
[h, H] = e3_meas(x, em);
r = x(ix.nrest);
nu = [acc(1:2) - h(1:2); wrap(head - h(3))];
Rm = diag([em.R_acc, em.R_acc, em.R_head]);
if ~isempty(zb)
    Hb = zeros(1, n);
    Hb(3) = -1;
    Hb(ix.bb) = 1;
    H = [H; Hb];
    nu = [nu; zb - (-x(3) + r(15))];
    Rm = blkdiag(Rm, em.R_baro);
end
if ~isempty(zg)
    Hg = zeros(3, n);
    Hg(:, ix.p) = eye(3);
    Hg(:, ix.beta) = eye(3);
    H = [H; Hg];
    nu = [nu; zg - (x(ix.np) + r(12:14))];
    Rm = blkdiag(Rm, em.R_gnss);
end
K = P*H.'/(H*P*H.' + Rm);
K(ix.consider, :) = 0;
dx = K*nu;
IKH = eye(n) - K*H;
P = IKH*P*IKH.' + K*Rm*K.';
P = (P + P.')/2;
% injection
x(ix.np) = x(ix.np) + dx(ix.p);
x(ix.nv) = x(ix.nv) + dx(ix.v);
x(ix.nq) = qmul(qexp(dx(ix.th)), x(ix.nq));
x(ix.nq) = x(ix.nq)/norm(x(ix.nq));
x(ix.nrest) = x(ix.nrest) + dx(10:end);
end

function S = skew(a)
S = [0, -a(3), a(2); a(3), 0, -a(1); -a(2), a(1), 0];
end

function q = qmul(a, b)
q = [a(1)*b(1) - a(2:4).'*b(2:4);
     a(1)*b(2:4) + b(1)*a(2:4) + [a(3)*b(4) - a(4)*b(3); a(4)*b(2) - a(2)*b(4); a(2)*b(3) - a(3)*b(2)]];
end

function q = qexp(th)
a = norm(th);
if a < 1e-12
    q = [1; th/2];
else
    q = [cos(a/2); sin(a/2)*th/a];
end
end

function d = wrap(d)
d = mod(d + pi, 2*pi) - pi;
end
