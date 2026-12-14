function o = wps_ekf_consts_aug(em, o, a)
%WPS_EKF_CONSTS_AUG Constants of WPS_EKF_STEP_AUG: E0 with stage 1b states (33 states).
%   o = WPS_EKF_CONSTS_AUG(em, o, a), o as WPS_EKF_CONSTS (o.mag3 false), a = the stage 1b
%   settings (SK8_PX4_PARAMS c.e0x): a.ea_sigma (2x1) and a.ea_tau, the coloured
%   accelerometer-model error (F1, states 24:25, body x, y, Gauss-Markov, estimated);
%   a.sa_sigma (4x1), the accelerometer scale / cross-axis consider states (F2, 26:29:
%   S_xx, S_xy, S_yx, S_yy on the horizontal specific force); a.sg_sigma (4x1), the gyro
%   x / y scale / cross-axis consider states (F2, 30:33: S_xx, S_xy, S_yx, S_yy on the x / y
%   rates). Adds Phi0, Ham0, Hg, I33, Qd (33 x 33), the prior blocks P0x and the index sets.
o = wps_ekf_consts(em, o);
n = 33;
o.ix_ea = 24:25;
o.ix_sa = 26:29;
o.ix_sg = 30:33;
o.ea_a = exp(-em.dt/a.ea_tau);
Phi0 = eye(n);
Phi0(1:23, 1:23) = o.Phi0;
Phi0(o.ix_ea, o.ix_ea) = o.ea_a*eye(2);
o.Phi0 = Phi0;
H = zeros(3, n);
H(:, 1:23) = o.Ham0;
H(1:2, o.ix_ea) = eye(2);
o.Ham0 = H;
Hg = zeros(2, n);
Hg(:, 1:23) = o.Hg;
o.Hg = Hg;
o.I23 = eye(n);
Q = zeros(n);
Q(1:23, 1:23) = em.Qd;
Q(o.ix_ea, o.ix_ea) = diag(a.ea_sigma(:).^2*(1 - o.ea_a^2));
o.Qd = Q;
o.P0x = diag([a.ea_sigma(:).^2; a.sa_sigma(:).^2; a.sg_sigma(:).^2]);
o.n = n;
end
