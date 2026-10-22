function o = wps_ekf_consts(em, o)
%WPS_EKF_CONSTS Constant parts of WPS_EKF_STEP for one run (model em, options o).
%   o = WPS_EKF_CONSTS(em, o) adds: Phi0 = I + dt F with the constant entries of
%   WPR_JAC (p wrt v, v wrt tilt, gust and GNSS-error decay), Ham0 (the constant
%   rows of the accelerometer / magnetometer Jacobian), Ram (its noise: em.R_am, or
%   with o.mag3 the accelerometer part and o.R_m3), Hg (GNSS), I2, I23.
dt = em.dt;
F = zeros(23);
F(1, 3) = 1;
F(2, 4) = 1;
F(3, 5) = em.g;
F(4, 6) = em.g;
F(15:16, 15:16) = -eye(2)/em.gust_tau;
F(17:18, 17:18) = em.F0(17:18, 17:18);
o.Phi0 = eye(23) + F*dt;
if o.mag3
    o.Ham0 = zeros(5, 23);
    o.Ram = blkdiag(em.R_am(1:2, 1:2), o.R_m3);
else
    o.Ham0 = zeros(3, 23);
    o.Ham0(3, 7) = 1;
    o.Ram = em.R_am;
end
o.Ham0(1, 8) = 1;
o.Ham0(2, 9) = 1;
o.Hg = zeros(2, 23);
o.Hg(1, 1) = 1;
o.Hg(2, 2) = 1;
o.Hg(1, 17) = 1;
o.Hg(2, 18) = 1;
o.I2 = eye(2);
o.I23 = eye(23);
end
