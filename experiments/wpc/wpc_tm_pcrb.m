function B = wpc_tm_pcrb(D, p, w)
%WPC_TM_PCRB Truth-model PCRB along one WP-R run (WP-C, 40 states, WPC_TM_INDEX).
%   B = WPC_TM_PCRB(D, p, w), D = WPR_SIMULATE(p, w, seed). Definition in
%   analysis/decision_criterion_wpc.md: the truth's equations (WPC_TM_FX, WPC_TM_HX)
%   with every truth error source a random constant (uniform within its bound,
%   variance bound^2/3), the G1 gyro Gauss-Markov bias, the truth gust and noise;
%   prior of p, v, tilt, heading, wind, gust, GNSS error = E0's initial covariance.
%   Riccati recursion in Joseph form; Jacobians of the discrete step by complex
%   step at the true state (D.xt_k and the drawn IMU errors D.ie), gyro reading as
%   input, GNSS before t_loss as recorded. Returns B.Ppp (2 x 2 x nl) and B.Pd
%   (40 x nl) on D's log grid, B.k_loss.
q = p.proto2d;
em = D.em;
ie = D.ie;
tx = wpc_tm_index();
ix = wpr_index();
dt = em.dt;
tm.dt = dt;
tm.g = em.g;
tm.m = em.m;
tm.drag = em.drag;
[tm.gust_a, s_g] = gauss_markov_coeffs(dt, q.gust.tau, q.gust.sigma);
[tm.beta_a, s_b] = gauss_markov_coeffs(dt, p.gnss.gm_tau, p.gnss.sigma_h);
[tm.gm_a, s_gm] = gauss_markov_coeffs(dt, w.g1.bg_gm_tau, w.g1.bg_gm_sigma);
sg = p.imu.gyro.noise_density;
qd = zeros(tx.n, 1);
qd(tx.th) = sg^2*dt;
qd(tx.psi) = sg^2*dt;
qd(tx.wg) = s_g^2;
qd(tx.beta) = s_b^2;
qd(tx.bgm) = s_gm^2;
Q = diag(qd);
Ram = diag([p.imu.acc.noise_density^2/dt*[1 1], p.mag.heading_noise^2]);
Rg = p.gnss.sigma_white^2*eye(2);
Hg = zeros(2, tx.n);
Hg(:, tx.p) = eye(2);
Hg(:, tx.beta) = eye(2);

% prior
[~, P0e] = wpr_init(D.z0{1}, D.z0{2}, D.z0{3}, em);
P = zeros(tx.n);
de = [ix.p, ix.v, ix.th, ix.psi, ix.wbar, ix.wg, ix.beta];
dm = [tx.p, tx.v, tx.th, tx.psi, tx.wbar, tx.wg, tx.beta];
P(dm, dm) = P0e(de, de);
u2 = @(b) b^2/3;
P(tx.ba0, tx.ba0) = u2(p.imu.acc.bias_bound)*eye(2);
P(tx.ca, tx.ca) = u2(p.imu.acc.temp_coef_bound)*eye(2);
sa = repmat(u2(p.imu.acc.cross_axis_bound), 6, 1);   % S21, S12, S13, S23: cross-axis
sa([1 4]) = u2(p.imu.acc.scale_bound);                 % S11, S22: scale factors
P(tx.Sa, tx.Sa) = diag(sa);
P(tx.bg0, tx.bg0) = u2(p.imu.gyro.bias_bound)*eye(3);
P(tx.bgm, tx.bgm) = w.g1.bg_gm_sigma^2*eye(3);
sgv = repmat(u2(p.imu.gyro.cross_axis_bound), 9, 1);
sgv([1 5 9]) = u2(p.imu.gyro.scale_bound);
P(tx.Sg, tx.Sg) = diag(sgv);
P(tx.kd, tx.kd) = w.est.sig0_kd^2*eye(2);

% true state in truth-model coordinates
tr = @(x23) [x23(ix.p); x23(ix.v); x23(ix.th); x23(ix.psi); x23(ix.wbar); x23(ix.wg); x23(ix.beta); ...
    ie.ba0(1:2); ie.ca(1:2); reshape(ie.Sa(1:2, :), 6, 1); ie.bg0; x23(ix.bg) - ie.bg0; ie.Sg(:); x23(ix.kd)];
nk = D.nk;
nl = numel(D.t);
B.Ppp = zeros(2, 2, nl);
B.Pd = zeros(tx.n, nl);
B.Ppp(:, :, 1) = P(tx.p, tx.p);
B.Pd(:, 1) = diag(P);
B.k_loss = D.k_loss;
h = 1e-20;
E = 1i*h*eye(tx.n);
xprev = tr(D.xt(:, 1));
t_loss = p.outage.t_loss;
for k = 1:nk
    Phi = imag(wpc_tm_fx(repmat(xprev, 1, tx.n) + E, D.gyro(:, k), tm))/h;
    P = Phi*P*Phi.' + Q;
    x = tr(D.xt_k(:, k));
    dT = p.imu.temp.dT*min(max((k*dt - t_loss)/p.outage.duration, 0), 1);
    H = imag(wpc_tm_hx(repmat(x, 1, tx.n) + E, dT, tm))/h;
    P = joseph(P, H, Ram);
    if ~isnan(D.gnss(1, k))
        P = joseph(P, Hg, Rg);
    end
    xprev = x;
    if mod(k, D.n_log) == 0
        j = k/D.n_log + 1;
        B.Ppp(:, :, j) = P(tx.p, tx.p);
        B.Pd(:, j) = diag(P);
    end
end
end

function P = joseph(P, H, Rm)
PHt = P*H.';
K = PHt/(H*PHt + Rm);
IKH = eye(size(P, 1)) - K*H;
P = IKH*P*IKH.' + K*Rm*K.';
P = (P + P.')/2;
end
