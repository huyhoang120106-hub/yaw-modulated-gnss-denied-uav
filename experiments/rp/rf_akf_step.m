function [x, P, A] = rf_akf_step(x, P, gyro, acc, head, zb, zg, zv, em, A)
%RF_AKF_STEP AKF5_STEP (frozen, not edited) for recorded flights: the compass is used once per compass sample (RF_criteria.md Section 12), with the one variance every filter has, not adapted (Section 13).
%   AKF5_STEP takes a heading with every 200 Hz step, which is right for the simulation (a new noisy heading at every step). A recorded compass gives about 2 samples a second. Repeating the last one 100 times makes the
%   residuals of IAE and VB look like those of a perfect compass, and their adapted noise shrinks to nothing. Used once per sample it still shrinks to a few degrees: a real compass is wrong slowly (a disturbance,
%   an offset), which residuals do not show. Neither paper adapts a compass.
%   [x, P, A] = RF_AKF_STEP(..., head, ...): head = [] without a new compass sample. A: AKF3_INIT's blocks with am = accelerometer x, y only (RF_MAKE). Everything else as AKF5_STEP.
ix = em.ix;
n = ix.n;
dt = em.dt;
if ~strcmp(em.kd_meas, 'schmidt')
    error('rf_akf_step:kd_meas', 'the akf5 competitors need em.kd_meas = ''schmidt'' (the drag scale is a consider state)');
end
[F, a, om] = e5x_dyn(x, gyro, acc, em);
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
Q(ix.v, ix.v) = Q(ix.v, ix.v) + em.acc_nd^2*dt*(R*R.');   % all three accelerometer axes feed the strapdown velocity (as E5X_STEP)
% nominal propagation (as E5X_STEP)
x(ix.np) = x(ix.np) + x(ix.nv)*dt + 0.5*a*dt^2;
x(ix.nv) = x(ix.nv) + a*dt;
x(ix.nq) = qmul(q, qexp(om*dt));
x(ix.nrest(9:11)) = ag.*wg;
x(ix.nrest(12:14)) = ab*bt;
P = Phi*P*Phi.' + Q;
keep = ones(n, 1);
keep(ix.consider) = 0;
% --- am: accelerometer x, y (2 rows) --------------------------------------------------------------
[h, H] = e3x_meas(x, em);
r = x(ix.nrest);
Racc = em.R_acc(:);
if numel(Racc) == 1
    Racc = [Racc; Racc];
end
[dx, P, A.am] = akf3_group_update('group', A.mode, P, acc(1:2) - h(1:2), H(1:2, :), diag(Racc), keep, A.am, A.n_iter);
% --- compass heading (1 row, at its own samples, fixed R as the GNSS velocity) ------------------------
if ~isempty(head)
    [d, P] = akf3_group_update('kf', P, wrap(head - h(3)) - H(3, :)*dx, H(3, :), em.R_head, keep);
    dx = dx + d;
end
% --- baro (1 row, its own group) ------------------------------------------------------------------
if ~isempty(zb)
    Hb = zeros(1, n);
    Hb(3) = -1;
    Hb(ix.bb) = 1;
    nb = zb - (-x(3) + r(15));
    [d, P, A.b] = akf3_group_update('group', A.mode, P, nb - Hb*dx, Hb, em.R_baro, keep, A.b, A.n_iter);
    dx = dx + d;
end
% --- GNSS position (3 rows) -----------------------------------------------------------------------
if ~isempty(zg)
    Hg = zeros(3, n);
    Hg(:, ix.p) = eye(3);
    Hg(:, ix.beta) = eye(3);
    ng = zg - (x(ix.np) + r(12:14));
    [d, P, A.g] = akf3_group_update('group', A.mode, P, ng - Hg*dx, Hg, em.R_gnss, keep, A.g, A.n_iter);
    dx = dx + d;
end
% --- GNSS velocity (3 rows, fixed R, as AKF3_STEP_V2) ---------------------------------------------------------
if ~isempty(zv)
    if ~isfield(em, 'R_vel')
        error('rf_akf_step:R_vel', 'em.R_vel (GNSS velocity variance, 3 x 1) is missing: build the flyer with P3N_FLYER_MAKE (fc.vel)');
    end
    Hv = zeros(3, n);
    Hv(:, ix.v) = eye(3);
    nv = zv(:) - x(ix.nv);
    [d, P] = akf3_group_update('kf', P, nv - Hv*dx, Hv, diag(em.R_vel(:)), keep);
    dx = dx + d;
end
% injection (once, as E5X_STEP)
x(ix.np) = x(ix.np) + dx(ix.p);
x(ix.nv) = x(ix.nv) + dx(ix.v);
x(ix.nq) = qmul(qexp(dx(ix.th)), x(ix.nq));
x(ix.nq) = x(ix.nq)/norm(x(ix.nq));
x(ix.nrest) = x(ix.nrest) + dx(ix.rest);
x(ix.nwz) = x(ix.nwz) + dx(ix.wz);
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
