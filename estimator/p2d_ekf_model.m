function em = p2d_ekf_model(p, u_drag, u_gust)
%P2D_EKF_MODEL Estimator model of the Phase 2 EKF for one run.
%   em = P2D_EKF_MODEL(p, u_drag, u_gust), u_drag (2x1) and u_gust (2x1) in
%   [-1, 1] drawn per run. Deliberate mismatch with the truth (PLAN.md):
%     D2 (x, y) = truth x (1 + p.drag.est_rel_error*u_drag),
%     gust sigma, tau = truth x (1 + q.est.gust_rel_error*u_gust).
%   The estimator does not model the IMU scale factors, cross-axis terms or
%   temperature drift; the bias random walks q_ba, q_bg stand for the drift.
%   Returns g, m, drag, dt, the constant part of the Jacobian (F0), the
%   discrete process noise Qd, measurement noises R_am (accelerometer x, y and
%   magnetometer heading; P2D_EKF_MEAS adds the drag-model error, relative
%   standard deviation drag_rel_sigma, std of the uniform +/-15% draw) and R_gnss, initial standard deviations (sig0) and
%   the decay factors of the Gauss-Markov states.
q = p.proto2d;
e = q.est;
ix = p2d_ekf_index();
dt = p.sim.dt_filter;
em.g = p.g;
em.m = p.uav.m;
em.dt = dt;
em.drag.d0 = p.drag.d0(1:2);
em.drag.D1 = p.drag.D1(1:2, 1:2);
em.drag.D2 = p.drag.D2(1:2, 1:2)*diag(1 + p.drag.est_rel_error*u_drag(:));
em.gust_sigma = q.gust.sigma*(1 + e.gust_rel_error*u_gust(1));
em.gust_tau = q.gust.tau*(1 + e.gust_rel_error*u_gust(2));
[em.gust_a, s_g] = gauss_markov_coeffs(dt, em.gust_tau, em.gust_sigma);
[em.beta_a, s_b] = gauss_markov_coeffs(dt, p.gnss.gm_tau, p.gnss.sigma_h);

F0 = zeros(ix.n);
F0(ix.p, ix.v) = eye(2);
F0(ix.v, ix.th) = p.g*eye(2);
F0(ix.psi, ix.bg(3)) = -1;
F0(ix.wg, ix.wg) = -eye(2)/em.gust_tau;
F0(ix.beta, ix.beta) = -eye(2)/p.gnss.gm_tau;
em.F0 = F0;

sg = p.imu.gyro.noise_density;
qd = zeros(ix.n, 1);
qd(ix.v) = e.q_v^2*dt;
qd(ix.th) = sg^2*dt;
qd(ix.psi) = sg^2*dt;
qd(ix.ba) = e.q_ba^2*dt;
qd(ix.bg) = e.q_bg^2*dt;
qd(ix.wbar) = e.q_wbar^2*dt;
qd(ix.wg) = s_g^2;
qd(ix.beta) = s_b^2;
em.Qd = diag(qd);

sa2 = p.imu.acc.noise_density^2/dt + e.acc_model_sigma^2;
em.R_am = diag([sa2, sa2, p.mag.heading_noise^2]);
em.drag_rel_sigma = p.drag.est_rel_error/sqrt(3);
em.R_gnss = p.gnss.sigma_white^2*eye(2);
em.mag_every = max(1, round(p.imu.rate/p.mag.rate));
em.gnss_every = round(p.imu.rate/p.gnss.rate);

% Initial uncertainty. The filter's b_a is the effective horizontal bias:
% initial bias plus the cross-axis response to the thrust (about g), both
% uniform within their bounds (variance bound^2/3).
em.sig0.v = e.sig0_v;
em.sig0.wbar = e.sig0_wbar;
em.sig0.ba = sqrt((p.imu.acc.bias_bound^2 + (p.imu.acc.cross_axis_bound*p.g)^2)/3);
em.sig0.bg = p.imu.gyro.bias_bound/sqrt(3);
em.sig0.acc = sqrt(sa2);
em.sig0.psi = p.mag.heading_noise;
em.sig0.gnss_gm = p.gnss.sigma_h;
em.sig0.gnss_white = p.gnss.sigma_white;
em.drag_inverse_iter = e.drag_inverse_iter;
end
