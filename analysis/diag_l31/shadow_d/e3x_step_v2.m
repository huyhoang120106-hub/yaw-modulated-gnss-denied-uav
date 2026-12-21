function [x, P, info] = e3x_step_v2(x, P, gyro, acc, head, zb, zg, zv, em)
% L31d DIAGNOSIS SHADOW (analysis/staged/env/L31d_diag.md; NOT the repo's file, which it shadows only on the path of DIAG_L31D_REPLAY): a copy of
% estimator/e3x_step_v2.m whose every difference is switched by the optional struct em.dd; without em.dd (or with all flags off) it is the repo
% step bit for bit (checked by DIAG_L31D_REPLAY variant 'base' against the recorded 1 Hz estimate). Flags (all NUMERIC diagnosis settings, scale factors / switches):
%   em.dd.nomeas  true: the horizontal accelerometer (drag-force) measurement rows are dropped (heading, baro, GNSS rows stay); the drag MODEL still drives the prediction.
%   em.dd.ins     true: IMU-only horizontal channel: the horizontal acceleration of the prediction is R (acc - b_a) + g (all three axes, as a strapdown INS), the drag model
%                 and the drag measurement are not used (its Jacobian rows are replaced accordingly).
%   em.dd.grav    true (with ins): PX4-style gravity-direction measurement (E0P_spec.md Section 5 row G): h = R' [0 0 -1], obs = (acc - b_a)/|acc - b_a|, R = em.dd.R_grav,
%                 applied while |acc - b_a|/g is within [em.dd.lo, em.dd.hi]; the 0.25 sigma gate is not applied (innovations are far inside it).
%   em.dd.dacc    2 x 1 NED [m/s^2] (with ins): a constant horizontal acceleration correction subtracted from the strapdown acceleration (a nav-frame accelerometer-bias fit).
%   em.dd.keepmeas true (with ins): the drag measurement rows are kept (the drag law then only measures v - w; prediction stays strapdown).
%   em.dd.rk      scalar >= 1: the accelerometer measurement variance R_acc is multiplied by rk after E3G_PRE has set it.
% Truth never enters (CLAUDE.md rule 5): only the sensor sample and the flyer's own state.
%E3X_STEP_V2 E2 v2 base: E3X_STEP (frozen, not edited) plus the GNSS VELOCITY (Doppler) measurement, 3 rows at the fixes.
%   [x, P, info] = E3X_STEP_V2(x, P, gyro, acc, head, zb, zg, zv, em): arguments as E3X_STEP plus zv, 3 x 1 NED ground velocity
%   sample ([] when there is no fix). Why: the PX4 diagnosis on 120 dev logs found the e3x base fuses the GNSS position only, so
%   its velocity at the loss was 0.57 m/s against PX4's 0.12 m/s; zv reached only the E2 post block (E3G_POST).
%   The measurement is z = v (the ground velocity nominal state x(ix.nv); no lever arm), H = [0 I 0 ...] on the error velocity ix.v,
%   noise em.R_vel (3 x 1 variances, from the receiver's reported speed accuracy, set by P3N_FLYER_MAKE; never from the truth).
%   With zv empty the step equals E3X_STEP bit for bit (tests/test_e3x_v2.m V0).
%   Differences to E3_EKF_STEP of E3X_STEP, each driven by em fields only:
%     mixed drag law em.dm (d0, D1, D2) with the drag scale kd (E3X_DRAG);
%     em.R_acc, 2 x 1: accelerometer variance per axis (a scalar is used for both axes);
%     em.kd_meas 'schmidt' (kd is a consider state) or 'inflate' (R_acc block += H_kd P_kd H_kd', H_kd = 0);
%     vertical mean wind state 39, random walk em.q_wz (inert while q_wz = 0 and its prior is 0);
%     Q rebuilt every step from em.sig_h, tau_h, q_wbar, sig_v, tau_v, q_wz.
%   info: Q, Rm (measurement covariance used), Racc_used (its accelerometer block), H (used), nu, x_pred,
%   P_pred (nominal state and covariance after the prediction, before the measurement update).
ix = em.ix;
n = ix.n;
dt = em.dt;
[F, a, om] = e3x_dyn(x, gyro, acc, em);
r = x(ix.nrest);
wg = r(9:11); bt = r(12:14);
q = x(ix.nq);
R = quat2rot_hamilton(q);
dd = struct('nomeas', false, 'ins', false, 'grav', false, 'keepmeas', false, 'dacc', [0; 0], 'rk', 1, 'R_grav', 1, 'lo', 0.9, 'hi', 1.1);
if isfield(em, 'dd')
    fn = fieldnames(em.dd);
    for ii = 1:numel(fn)
        dd.(fn{ii}) = em.dd.(fn{ii});
    end
end
if dd.ins
    fbi = acc(:) - r(1:3);
    a = [0; 0; em.g] + R*fbi;
    a(1:2) = a(1:2) - dd.dacc(:);
    F(ix.v, :) = 0;
    F(ix.v, ix.th) = -skew(R*fbi);
    F(ix.v, ix.ba) = -R;
end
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
% nominal propagation
x(ix.np) = x(ix.np) + x(ix.nv)*dt + 0.5*a*dt^2;
x(ix.nv) = x(ix.nv) + a*dt;
x(ix.nq) = qmul(q, qexp(om*dt));
x(ix.nrest(9:11)) = ag.*wg;
x(ix.nrest(12:14)) = ab*bt;
P = Phi*P*Phi.' + Q;
info.Q = Q;
info.x_pred = x;
info.P_pred = P;
% measurements at the prediction
[h, H] = e3x_meas(x, em);
r = x(ix.nrest);
nu = [acc(1:2) - h(1:2); wrap(head - h(3))];
Racc = em.R_acc(:);
if numel(Racc) == 1
    Racc = [Racc; Racc];
end
Racc = dd.rk*Racc;
Rm = diag([Racc; em.R_head]);
switch em.kd_meas
    case 'schmidt'
    case 'inflate'
        Hk = H(1:2, ix.kd);
        Rm(1:2, 1:2) = Rm(1:2, 1:2) + Hk*P(ix.kd, ix.kd)*Hk.';
        H(1:2, ix.kd) = 0;
    otherwise
        error('e3x_step:kd_meas', 'em.kd_meas must be ''schmidt'' or ''inflate''.');
end
if dd.nomeas || (dd.ins && ~dd.keepmeas)
    H = H(3, :);
    nu = nu(3);
    Rm = em.R_head;
    Racc = [NaN; NaN];
end
if dd.ins && dd.grav
    ngv = norm(fbi)/em.g;
    if ngv >= dd.lo && ngv <= dd.hi
        ug = [0; 0; -1];
        Hg3 = zeros(3, n);
        Hg3(:, ix.th) = R.'*skew(ug);
        H = [H; Hg3];
        nu = [nu; fbi/norm(fbi) - R.'*ug];
        Rm = blkdiag(Rm, dd.R_grav*eye(3));
    end
end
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
if ~isempty(zv)
    if ~isfield(em, 'R_vel')
        error('e3x_step_v2:R_vel', 'em.R_vel (GNSS velocity variance, 3 x 1) is missing: build the flyer with P3N_FLYER_MAKE (fc.vel)');
    end
    Hv = zeros(3, n);
    Hv(:, ix.v) = eye(3);
    H = [H; Hv];
    nu = [nu; zv(:) - x(ix.nv)];
    Rm = blkdiag(Rm, diag(em.R_vel(:)));
end
info.Rm = Rm;
info.Racc_used = diag(Racc);
info.H = H;
info.nu = nu;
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

function S = skew(a)
S = [0, -a(3), a(2); a(3), 0, -a(1); -a(2), a(1), 0];
end
