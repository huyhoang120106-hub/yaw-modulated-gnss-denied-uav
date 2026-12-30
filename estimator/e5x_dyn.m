function [F, a, om, fb] = e5x_dyn(x, gyro, acc, em)
%E5X_DYN Continuous error-state Jacobian F (39 x 39) of the strapdown e5x at the nominal x (40), the nominal acceleration a (NED), the
%   corrected body rate om and the body specific force fb. E2 v5 (analysis/staged/env/E2v5_design.md Section 2): the velocity is predicted from
%   the ACCELEROMETER, v_dot = R (f_meas - b_a) + g (as an INS or PX4 EKF2), not from the drag model as E3X_DYN does; the drag enters only as a
%   measurement (E3X_MEAS). State layout, wind, gyro and GNSS-error rows are those of E3X_DYN (E3X_INDEX).
%   [F, a, om, fb] = E5X_DYN(x, gyro, acc, em): gyro, acc 3 x 1 body samples; em as E3X_MODEL (em.ix, em.g).
%   fb = [(I - S_a) (acc_xy - ba_xy); acc_z - ba_z] (first order in S_a, the inverse of the measurement model acc_xy = (I + S_a) f_xy + b_a),
%   a = [0; 0; g] + R fb. Velocity rows: F(v, th) = -skew(R fb), F(v, ba) = R blkdiag(-(I - S_a), -1), F(v, S_a) = R [-u1 -u2 0 0; 0 0 -u1 -u2; 0 0 0 0]
%   with u = acc_xy - ba_xy; the drag, kd and the wind states do not drive the velocity (their columns of F(v, :) are zero). Sensor samples and em only.
ix = em.ix;
n = ix.n;
g = em.g;
r = x(ix.nrest);                       % error-state layout 10:38 in nominal 11:39
ba = r(1:3); bg = r(4:6);
s = r(16); cc = r(17:18);
Sa = r(22:25);
Sg = r(26:29);
q = x(ix.nq);
R = quat2rot_hamilton(q);
wz = (gyro(3) - bg(3))/(1 + s);
uxy = [gyro(1) - bg(1) - cc(1)*wz; gyro(2) - bg(2) - cc(2)*wz];
om = [uxy - [Sg(1)*uxy(1) + Sg(2)*uxy(2); Sg(3)*uxy(1) + Sg(4)*uxy(2)]; wz];   % (I + S_g)^-1 to first order
SaM = [Sa(1) Sa(2); Sa(3) Sa(4)];
u = acc(1:2) - ba(1:2);
fb = [u - SaM*u; acc(3) - ba(3)];
% Jacobian
F = zeros(n);
F(ix.p, ix.v) = eye(3);
F(ix.v, ix.th) = -skew(R*fb);
F(ix.v, ix.ba) = R*blkdiag(-(eye(2) - SaM), -1);
F(ix.v, ix.Sa) = R*[-u(1) -u(2) 0 0; 0 0 -u(1) -u(2); 0 0 0 0];
Ms = eye(2) - [Sg(1) Sg(2); Sg(3) Sg(4)];   % d om_xy / d u_xy
k1 = 1/(1 + s);
F(ix.th, ix.bg) = R*[-Ms, Ms*cc*k1; 0 0 -k1];
F(ix.th, ix.s) = R*[Ms*cc*wz*k1; -wz*k1];
F(ix.th, ix.c) = R*[-Ms*wz; 0 0];
F(ix.th, ix.Sg) = R*[-uxy(1) -uxy(2) 0 0; 0 0 -uxy(1) -uxy(2); 0 0 0 0];
tw = [em.tau_h; em.tau_h; em.tau_v];
F(ix.wg, ix.wg) = -diag(1./tw);
F(ix.beta, ix.beta) = -eye(3)/em.beta_tau;
a = [0; 0; g] + R*fb;
end

function S = skew(a)
S = [0, -a(3), a(2); a(3), 0, -a(1); -a(2), a(1), 0];
end
