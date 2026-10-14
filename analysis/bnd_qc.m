function [Qc, P0] = bnd_qc(b, opt)
%BND_QC White process noise (continuous, diagonal) and prior at t = 0 of the WP1 model.
%   [Qc, P0] = BND_QC(b, opt), opt as in BND_PCRB. Qc (32 x 1) [unit^2/s]:
%     v      b.q_v^2 (thrust and model error, Phase 2)
%     th     b.gyro_density^2 (gyro white noise; the error th' = -R n_g)
%     ba, bg b.q_ba^2, b.q_bg^2 (random walks, Phase 2)
%     wd     2 dwdt^2/tau_wd, wg 2 sigma_g^2/tau_g, beta 2 sigma_gm^2/tau_gm
%            (Gauss-Markov with these stationary std)
%     p, wm, kd, bm  none (wm' = wd; kd, b_m constant)
%   P0 diagonal from b.sig0; wd, wg, beta at their stationary std; kd at
%   b.drag_scale_sigma; b_m per axis opt.mag_acc cos(dip) (BND_PCRB).
I = bnd_index();
q = zeros(I.ne, 1);
q(I.e.v) = b.q_v^2;
q(I.e.th) = b.gyro_density^2;
q(I.e.ba) = b.q_ba^2;
q(I.e.bg) = b.q_bg^2;
q(I.e.wd) = 2*opt.dwdt^2/opt.tau_wd;
q(I.e.wg) = 2*b.gust_sigma.^2./b.gust_tau;
q(I.e.beta) = 2*b.gnss_gm^2/b.gnss_tau;
Qc = q;
s = zeros(I.ne, 1);
s(I.e.p) = b.sig0.p;
s(I.e.v) = b.sig0.v;
s(I.e.th) = [b.sig0.tilt; b.sig0.tilt; b.sig0.yaw];
s(I.e.ba) = b.sig0.ba;
s(I.e.bg) = b.sig0.bg;
s(I.e.wm) = b.sig0.wm;
s(I.e.wd) = opt.dwdt;
s(I.e.wg) = b.gust_sigma;
s(I.e.kd) = b.drag_scale_sigma;
s(I.e.bm) = opt.mag_acc*b.mag_cos_dip;
s(I.e.beta) = b.gnss_gm;
P0 = diag(s.^2);
end
