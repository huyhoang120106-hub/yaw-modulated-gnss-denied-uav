function xdot = bnd_f(x, u, m)
%BND_F State derivative of the WP1 model (BND_INDEX layout).
%   xdot = BND_F(x, u, m), u.T thrust [N], u.omega_m gyro reading (3x1),
%   m from BND_MODEL_PARAMS. Phase 1 dynamics (OBS_F) with the wind split:
%     v'  = g e3 - (T/m) R e3 + R f_d/m,  f_d = OBS_DRAG with D1, D2 scaled by
%           (1 + kd) per body axis, air-relative velocity v - wm - wg
%     q'  = q * [0; omega_m - bg]/2,  ba' = bg' = kd' = bm' = 0
%     wm' = wd,  wd' = -wd/tau_wd,  wg' = -wg./tau_g,  beta' = -beta/tau_beta
I = m.I;
x = x(:);
R = quat2rot_hamilton(x(I.x.q));
w = x(I.x.wm) + x(I.x.wg);
md = m;
md.D2 = diag(1 + x(I.x.kd))*m.D2;
md.D1 = diag(1 + x(I.x.kd))*m.D1;
fd = obs_drag(R, x(I.x.v) - w, md);
e3 = [0; 0; 1];
xdot = zeros(I.nx, 1);
xdot(I.x.p) = x(I.x.v);
xdot(I.x.v) = m.g*e3 - (u.T/m.m)*(R*e3) + (R*fd)/m.m;
xdot(I.x.q) = quat_mult(x(I.x.q), [0; u.omega_m - x(I.x.bg)])/2;
xdot(I.x.wm) = x(I.x.wd);
xdot(I.x.wd) = -x(I.x.wd)/m.tau_wd;
xdot(I.x.wg) = -x(I.x.wg)./m.tau_g;
xdot(I.x.beta) = -x(I.x.beta)/m.tau_beta;
end
