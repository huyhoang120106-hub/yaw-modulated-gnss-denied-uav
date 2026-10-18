function em = wpr_model(p, w, u_drag, u_gust)
%WPR_MODEL Estimator model of WP-R for one run (23 states, WPR_INDEX).
%   em = WPR_MODEL(p, w, u_drag, u_gust), w = WPR_PARAMS(p), u_drag, u_gust the
%   per-run draws of P2D_EKF_MODEL (same mismatch: estimator D2 = truth x
%   (1 + 0.15 u), gust sigma, tau = truth x (1 + 0.2 u)). Starts from
%   P2D_EKF_MODEL and changes:
%     Qd     23 x 23; gyro-bias random walk w.est.q_bg (IMU level G1); s, c, kd
%            constant (no process noise);
%     R_am   accelerometer white noise + model error, magnetometer heading; the
%            drag-model error enters through kd, so no drag term is added;
%     sig0   priors of s, c (ICM tolerance) and kd (+/-15%); w.est.sig0_bg and
%            w.est.sig0_ba, when present, replace the gyro and accelerometer bias
%            priors (IMU levels other than G1, WPT_LEVEL);
%     em18   the Phase 2 model with the G1 gyro bias (for E0-P2).
em = p2d_ekf_model(p, u_drag, u_gust);
ix = wpr_index();
dt = em.dt;
qd = zeros(ix.n, 1);
qd(1:18) = diag(em.Qd);
qd(ix.bg) = w.est.q_bg^2*dt;
em18 = em;
em18.Qd = diag(qd(1:18));
em.em18 = em18;
em.Qd = diag(qd);
em.sig0.s = w.est.sig0_s;
em.sig0.c = w.est.sig0_c;
em.sig0.kd = w.est.sig0_kd;
if isfield(w.est, 'sig0_bg')
    em.sig0.bg = w.est.sig0_bg;
end
if isfield(w.est, 'sig0_ba')
    em.sig0.ba = w.est.sig0_ba;
end
em.jac_floor = w.est.jac_floor;
em.n = ix.n;
end
