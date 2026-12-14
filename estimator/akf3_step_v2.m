function [x, P, A, info] = akf3_step_v2(x, P, gyro, acc, head, zb, zg, zv, em, A)
%AKF3_STEP_V2 AKF3_STEP (frozen, not edited) plus the GNSS VELOCITY group (E2 v2 base, same as E3X_STEP_V2): after the GNSS position group,
%   a 4th sequential group of 3 rows, z = v, H = [0 I 0 ...] on ix.v, FIXED noise em.R_vel (not adapted: the competitors' adaptive block
%   stays on the three groups of AKF3_STEP; PX4 has no adaptive velocity noise either), consider mask as the other groups. zv [] = no fix; with
%   zv empty the step equals AKF3_STEP bit for bit. Original header follows.
%AKF3_STEP Stage S5, ticket T-A: one step of the published noise-adaptive competitors on the e3x core (S5_design.md Section 7 A):
%   IAE-R (Mohamed & Schwarz 1999) or VB-AKF (Sarkka & Nummenmaa 2009), the 3D port of AKF_EKF_STEP (stage G3e, R only).
%   [x, P, A, info] = AKF3_STEP(x, P, gyro, acc, head, zb, zg, em, A): arguments and states as E3X_STEP; A = AKF3_INIT.
%   The prediction is E3X_STEP's (same model, same Q); the measurement update is in sequential groups, each with its own
%   adaptive block: am (accelerometer x, y and heading, 3 rows, at every step), baro (1 row, its own group, at its epochs), GNSS
%   (3 rows, at fixes). The default R of a group (before its window is full) is em.R_acc, em.R_head, em.R_baro, em.R_gnss as in
%   E3X_STEP, so with no window full the step equals E3X_STEP's (check K of tests/test_akf3.m; with all three groups present
%   and the consider mask, sequential differs from E3X_STEP's batch update by the mask's order dependence, as in 2D). The
%   consider mask is E3X_STEP's (K rows of ix.consider zero, Joseph form). The groups share ONE error-state correction: the
%   later groups' residuals are reduced by H dx of the earlier ones (their measurement functions are linear in the states, am's is
%   evaluated at the prediction as in E3X_STEP), and dx is injected once at the end as E3X_STEP does. em.kd_meas must be 'schmidt'
%   (the drag scale is a consider state, as the 2D competitors). Nothing here reads the truth.
%   info: Q, x_pred, P_pred (after the prediction), nu (innovations of the groups at the prediction, stacked), and when requested
%   the adapted noise after the step (AKF3_SNAP) as R_am, R_b, R_g.
ix = em.ix;
n = ix.n;
dt = em.dt;
if ~strcmp(em.kd_meas, 'schmidt')
    error('akf3_step:kd_meas', 'the akf3 competitors need em.kd_meas = ''schmidt'' (the drag scale is a consider state)');
end
if size(P, 1) ~= A.nx || n ~= A.nx
    error('akf3_step:nx', 'A was made for %d error states, P has %d, the model %d', A.nx, size(P, 1), n);
end
[F, a, om] = e3x_dyn(x, gyro, acc, em);
r = x(ix.nrest);
wg = r(9:11); bt = r(12:14);
q = x(ix.nq);
R = quat2rot_hamilton(q);
tw = [em.tau_h; em.tau_h; em.tau_v];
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
qd(ix.wz) = em.q_wz^2*dt;
qd(ix.wg) = sw.^2.*(1 - ag.^2);
qd(ix.beta) = em.beta_sig.^2*(1 - ab^2);
Q = diag(qd);
Q(ix.v, ix.v) = Q(ix.v, ix.v) + em.acc_nd^2*dt*(R(:, 3)*R(:, 3).');
% nominal propagation (as E3X_STEP)
x(ix.np) = x(ix.np) + x(ix.nv)*dt + 0.5*a*dt^2;
x(ix.nv) = x(ix.nv) + a*dt;
x(ix.nq) = qmul(q, qexp(om*dt));
x(ix.nrest(9:11)) = ag.*wg;
x(ix.nrest(12:14)) = ab*bt;
P = Phi*P*Phi.' + Q;
info.Q = Q;
info.x_pred = x;
info.P_pred = P;
keep = ones(n, 1);
keep(ix.consider) = 0;
% --- am: accelerometer x, y and heading (3 rows) --------------------------------------------------
[h, H] = e3x_meas(x, em);
r = x(ix.nrest);
nu = [acc(1:2) - h(1:2); wrap(head - h(3))];
Racc = em.R_acc(:);
if numel(Racc) == 1
    Racc = [Racc; Racc];
end
R0 = diag([Racc; em.R_head]);
[dx, P, A.am] = akf3_group_update('group', A.mode, P, nu, H, R0, keep, A.am, A.n_iter);
info.nu = nu;
% --- baro (1 row, its own group) ------------------------------------------------------------------
if ~isempty(zb)
    Hb = zeros(1, n);
    Hb(3) = -1;
    Hb(ix.bb) = 1;
    nb = zb - (-x(3) + r(15));
    [d, P, A.b] = akf3_group_update('group', A.mode, P, nb - Hb*dx, Hb, em.R_baro, keep, A.b, A.n_iter);
    dx = dx + d;
    info.nu = [info.nu; nb];
end
% --- GNSS position (3 rows) -----------------------------------------------------------------------
if ~isempty(zg)
    Hg = zeros(3, n);
    Hg(:, ix.p) = eye(3);
    Hg(:, ix.beta) = eye(3);
    ng = zg - (x(ix.np) + r(12:14));
    [d, P, A.g] = akf3_group_update('group', A.mode, P, ng - Hg*dx, Hg, em.R_gnss, keep, A.g, A.n_iter);
    dx = dx + d;
    info.nu = [info.nu; ng];
end
% --- GNSS velocity (3 rows, fixed R; E2 v2) ---------------------------------------------------------
if ~isempty(zv)
    if ~isfield(em, 'R_vel')
        error('akf3_step_v2:R_vel', 'em.R_vel (GNSS velocity variance, 3 x 1) is missing: build the flyer with P3N_FLYER_MAKE (fc.vel)');
    end
    Hv = zeros(3, n);
    Hv(:, ix.v) = eye(3);
    nv = zv(:) - x(ix.nv);
    [d, P] = akf3_group_update('kf', P, nv - Hv*dx, Hv, diag(em.R_vel(:)), keep);
    dx = dx + d;
    info.nu = [info.nu; nv];
end
% injection (once, as E3X_STEP)
x(ix.np) = x(ix.np) + dx(ix.p);
x(ix.nv) = x(ix.nv) + dx(ix.v);
x(ix.nq) = qmul(qexp(dx(ix.th)), x(ix.nq));
x(ix.nq) = x(ix.nq)/norm(x(ix.nq));
x(ix.nrest) = x(ix.nrest) + dx(ix.rest);
x(ix.nwz) = x(ix.nwz) + dx(ix.wz);
if nargout > 3
    sn = akf3_snap(A);
    info.R_am = sn.R_am;
    info.R_b = sn.R_b;
    info.R_g = sn.R_g;
end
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
