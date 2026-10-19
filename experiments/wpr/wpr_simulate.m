function D = wpr_simulate(p, w, seed)
%WPR_SIMULATE One WP-R run: truth, sensors, E0 in the loop, and the PCRB along the truth.
%   D = WPR_SIMULATE(p, w, seed), w = WPR_PARAMS(p). The draws follow P2D_RUN
%   (same order, same RAND_STREAM), then the G1 gyro Gauss-Markov bias: 3 initial
%   values and 3 x nk increments. Truth: P2D_TRUTH_STEP on the WPR_REFERENCE path;
%   IMU (P2D_IMU) with the drawn errors, gyro thermal drift off and the G1 bias
%   added (WPR_PARAMS); accelerometer thermal drift as Phase 2. E0 (WPR_EKF_STEP)
%   flies the vehicle through P2D_CONTROLLER (its drag scaled by the estimated kd);
%   no estimator reads the truth (CLAUDE.md rule 5).
%   PCRB: the covariance recursion of the same 23-state model with the Jacobians at
%   the true state (gyro reading as input), the true gust parameters and kd at its
%   true value (estimator D2 x kd = truth D2), from E0's initial covariance.
%   Options (WP-T): w.no_pcrb = true skips the PCRB (D.pcrb NaN); w.lvl (WPT_LEVEL)
%   replaces the IMU error model of G1 by another level: Gaussian turn-on biases
%   sqrt(2) erfinv(u) x lvl.sig0_bg / sig0_ba from the same uniform draws, no scale
%   factor or cross-axis (lvl.scale = false), accelerometer thermal drift x
%   lvl.acc_thermal, the gyro Gauss-Markov bias from lvl.bg_gm_sig0 at t = 0, and an
%   accelerometer Gauss-Markov bias (lvl.ba_gm_*) whose draws (2 initial values,
%   2 x nk increments) follow all the others.
%
%   D fields:
%     seed, t (log grid), k_loss, nk, n_log, em (WPR_MODEL), ie (IMU errors)
%     gyro (3 x nk), am (3 x nk: acc x, y, heading), gnss (2 x nk, NaN = no fix)
%     z0 = {acc0, mag0, gnss0} (initialization samples)
%     xt (23 x nl) true state in estimator coordinates (WPR_INDEX), log grid
%     e0.x, e0.Pd (23 x nl), e0.Ppp (2 x 2 x nl), e0.trPba (1 x nl)
%     e0.Xf, e0.Xp (23 x (nk - k_loss + 1)), e0.Pf, e0.Pp (23 x 23 x ...): E0 from
%       t_loss (column 1 = filtered state at t_loss; Xp, Pp column 1 unused)
%     e0.x_loss, e0.P_loss (filtered at t_loss); e0.time (s, filter only)
%     pcrb.Ppp (2 x 2 x nl), pcrb.Pd (23 x nl)
%     xt_k (23 x nk) true state after every step (for the truth-model PCRB, WP-C)
q = p.proto2d;
ix = wpr_index();
dt = p.sim.dt_filter;
t_loss = p.outage.t_loss;
nk = round(q.t_end/dt);
k_loss = round(t_loss/dt);
n_log = round(w.log_dt/dt);
nsub = q.n_sub;

% --- draws, P2D_RUN order, then G1 ------------------------------------------------
rs = rand_stream(seed);
u_imu = 2*stream_rand(rs, 30, 1) - 1;
u_drag = 2*stream_rand(rs, 2, 1) - 1;
u_gust = 2*stream_rand(rs, 2, 1) - 1;
z_init = stream_randn(rs, 9, 1);
Ngust = stream_randn(rs, 2, nk*nsub);
Ngyro = stream_randn(rs, 3, nk);
Nacc = stream_randn(rs, 2, nk);
Nmag = stream_randn(rs, 1, nk);
Nbeta = stream_randn(rs, 2, nk);
Ngnss = stream_randn(rs, 2, nk);
z_gm = stream_randn(rs, 3, 1);
Ngm = stream_randn(rs, 3, nk);
with_pcrb = ~(isfield(w, 'no_pcrb') && w.no_pcrb);
has_lvl = isfield(w, 'lvl');

ie = imu_draw_errors(p.imu, u_imu);
ie.cg = w.g1.gyro_thermal*ie.cg;
bam = zeros(2, 1);
a_am = 0;
s_am = 0;
if has_lvl
    L = w.lvl;
    z_am = stream_randn(rs, 2, 1);
    Nam = stream_randn(rs, 2, nk);
    if L.turn_on_gauss
        zu = sqrt(2)*erfinv(u_imu(:));
        ie.ba0 = L.sig0_ba(:).*zu(1:3);
        ie.bg0 = L.sig0_bg*zu(16:18);
    end
    if ~L.scale
        ie.Sa = zeros(3);
        ie.Sg = zeros(3);
    end
    ie.ca = L.acc_thermal*ie.ca;
    [a_am, s_am] = gauss_markov_coeffs(dt, L.ba_gm_tau, sqrt(L.ba_gm_q*L.ba_gm_tau/2));
    bam = L.ba_gm_sig0*z_am;
end
tm = p2d_truth_model(p);
em = wpr_model(p, w, u_drag, u_gust);
cm.kp = q.ctrl.wn^2;
cm.kd = 2*q.ctrl.zeta*q.ctrl.wn;
cm.tau_tilt = q.ctrl.tau_tilt;
cm.k_yaw = q.ctrl.k_yaw;
cm.tilt_max = q.ctrl.tilt_max;
s_gyro = p.imu.gyro.noise_density/sqrt(dt);
s_acc = p.imu.acc.noise_density/sqrt(dt);
s_mag = p.mag.heading_noise;
s_gnss = p.gnss.sigma_white;
[a_beta, s_beta] = gauss_markov_coeffs(dt, p.gnss.gm_tau, p.gnss.sigma_h);
[a_gm, s_gm] = gauss_markov_coeffs(dt, w.g1.bg_gm_tau, w.g1.bg_gm_sigma);
dT_end = p.imu.temp.dT;

% truth-parameter model for the PCRB
et = em;
et.gust_tau = q.gust.tau;
[et.gust_a, s_gt] = gauss_markov_coeffs(dt, q.gust.tau, q.gust.sigma);
et.Qd(ix.wg, ix.wg) = s_gt^2*eye(2);
kd_true = diag(tm.drag.D2)./diag(em.drag.D2);
s_true = ie.Sg(3, 3)/(1 + ie.Sg(3, 3));
c_true = ie.Sg(1:2, 3)/(1 + ie.Sg(3, 3));

% --- initial truth (as P2D_RUN) ---------------------------------------------------
wbar = tm.wbar;
wg = q.gust.sigma*z_init(1:2);
beta = p.gnss.sigma_h*z_init(3:4);
bgm = w.g1.bg_gm_sigma*z_gm;
if has_lvl
    bgm = w.lvl.bg_gm_sig0*z_gm;
end
xt = [zeros(4, 1); p2d_trim_tilt(wbar + wg, q.psi0, tm); q.psi0; wg];
fd = p2d_drag(rot2d(q.psi0).'*(-wbar - wg), tm.drag);
f_body = [fd/tm.m; -tm.g*sqrt(1 + xt(5:6).'*xt(5:6))];
[~, acc0] = p2d_imu(zeros(3, 1), f_body, ie, 0, zeros(3, 1), s_acc*z_init(5:6));
mag0 = wrap_pi(q.psi0 + p.mag.disturbance + s_mag*z_init(7));
gnss0 = xt(1:2) + beta + s_gnss*z_init(8:9);
[xh, P] = wpr_init(acc0, mag0, gnss0, em);
Pb = P;
true23 = @(xt, f_body, beta, bgm, bam, dT) [xt(1:7); ie.ba0(1:2) + ie.ca(1:2)*dT + ie.Sa(1:2, :)*f_body + bam; ...
    ie.bg0 + ie.cg*dT + bgm; wbar; xt(8:9); beta; s_true; c_true; kd_true];
xtp = true23(xt, f_body, beta, bgm, bam, 0);
if ~with_pcrb
    Pb = NaN(ix.n);
end

% --- storage -----------------------------------------------------------------------
nl = floor(nk/n_log) + 1;
ns = nk - k_loss + 1;
D.seed = seed;
D.t = (0:nl-1)*w.log_dt;
D.k_loss = k_loss;
D.nk = nk;
D.n_log = n_log;
D.em = em;
D.ie = ie;
D.u_drag = u_drag;
D.u_gust = u_gust;
D.z0 = {acc0, mag0, gnss0};
D.gyro = zeros(3, nk);
D.am = zeros(3, nk);
D.gnss = NaN(2, nk);
D.xt = zeros(ix.n, nl);
D.e0.x = zeros(ix.n, nl);
D.e0.Pd = zeros(ix.n, nl);
D.e0.Ppp = zeros(2, 2, nl);
D.e0.trPba = zeros(1, nl);
D.e0.Xf = zeros(ix.n, ns);
D.e0.Xp = zeros(ix.n, ns);
D.e0.Pf = zeros(ix.n, ix.n, ns);
D.e0.Pp = zeros(ix.n, ix.n, ns);
D.pcrb.Ppp = zeros(2, 2, nl);
D.pcrb.Pd = zeros(ix.n, nl);
D.xt_k = zeros(ix.n, nk);
D = log_sample(D, 1, xtp, xh, P, Pb, ix);
t_filter = 0;
jl = 1;

for k = 1:nk
    t0 = (k - 1)*dt;
    t1 = k*dt;
    ref = wpr_reference(t0, q, w, t_loss);
    emc = em;
    emc.drag.D2 = em.drag.D2*diag(xh(ix.kd));
    w_cmd = p2d_controller(xh, ref, cm, emc);
    [xt, f_body] = p2d_truth_step(xt, w_cmd, wbar, tm, Ngust(:, (k - 1)*nsub + (1:nsub)));
    dT = dT_end*min(max((t1 - t_loss)/p.outage.duration, 0), 1);
    [gyro, acc] = p2d_imu(w_cmd, f_body, ie, dT, s_gyro*Ngyro(:, k), s_acc*Nacc(:, k));
    gyro = gyro + bgm;
    bgm = a_gm*bgm + s_gm*Ngm(:, k);
    if has_lvl
        acc = acc + bam;
        bam = a_am*bam + s_am*Nam(:, k);
    end
    beta = a_beta*beta + s_beta*Nbeta(:, k);
    mag = wrap_pi(xt(7) + p.mag.disturbance + s_mag*Nmag(k));
    z_am = [acc; mag];
    z_g = [];
    if k < k_loss && mod(k, em.gnss_every) == 0
        z_g = xt(1:2) + beta + s_gnss*Ngnss(:, k);
        D.gnss(:, k) = z_g;
    end
    D.gyro(:, k) = gyro;
    D.am(:, k) = z_am;

    tic_f = tic;
    [xh, P, xp, Pp] = wpr_ekf_step(xh, P, gyro, z_am, z_g, em);
    t_filter = t_filter + toc(tic_f);

    % PCRB along the truth (Jacobians at the true state before / after the step)
    if with_pcrb
        Phi = wpr_jac(xtp, gyro, et);
        Pb = Phi*Pb*Phi.' + et.Qd;
    end
    xtp = true23(xt, f_body, beta, bgm, bam, dT);
    D.xt_k(:, k) = xtp;
    if with_pcrb
        [~, H, Rm] = wpr_meas(xtp, et, 'accmag');
        Pb = joseph(Pb, H, Rm);
        if ~isempty(z_g)
            [~, H, Rm] = wpr_meas(xtp, et, 'gnss');
            Pb = joseph(Pb, H, Rm);
        end
    end

    if k >= k_loss
        j = k - k_loss + 1;
        D.e0.Xf(:, j) = xh;
        D.e0.Pf(:, :, j) = P;
        D.e0.Xp(:, j) = xp;
        D.e0.Pp(:, :, j) = Pp;
    end
    if mod(k, n_log) == 0
        jl = jl + 1;
        D = log_sample(D, jl, xtp, xh, P, Pb, ix);
    end
end
D.e0.x_loss = D.e0.Xf(:, 1);
D.e0.P_loss = D.e0.Pf(:, :, 1);
D.e0.time = t_filter;
D.e0.time_per_step = t_filter/nk;
end

function D = log_sample(D, j, xtp, xh, P, Pb, ix)
D.xt(:, j) = xtp;
D.e0.x(:, j) = xh;
D.e0.Pd(:, j) = diag(P);
D.e0.Ppp(:, :, j) = P(ix.p, ix.p);
D.e0.trPba(j) = trace(P(ix.ba, ix.ba));
D.pcrb.Ppp(:, :, j) = Pb(ix.p, ix.p);
D.pcrb.Pd(:, j) = diag(Pb);
end

function P = joseph(P, H, Rm)
PHt = P*H.';
K = PHt/(H*PHt + Rm);
IKH = eye(size(P, 1)) - K*H;
P = IKH*P*IKH.' + K*Rm*K.';
P = (P + P.')/2;
end
