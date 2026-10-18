function r = diag2_run(p, d, cs, policy, seed)
%DIAG2_RUN One closed-loop run of a Gate 2 diagnostic case.
%   r = DIAG2_RUN(p, d, cs, policy, seed), d = DIAG2_PARAMS(p), cs one of
%   d.cases. Same as P2D_RUN with configuration 'main' (same draws in the same
%   order, so a seed gives the same IMU errors, model errors and noise in every
%   case), except:
%     cs.gyro_ideal  gyro scale factors and cross-axis set to zero after the draw
%     cs.amp         sweep amplitude Psi (after t_loss, and before it in D2, D3)
%     cs.pre_sweep   alternating sweep over the last d.pre_sweep_periods sweep
%                    periods before t_loss, for every policy (DIAG2_REFERENCE)
%     cs.aug         estimator with the gyro scale factor and cross-axis states
%                    (DIAG2_AUG_PREDICT); their estimate and truth are logged
%     cs.wind        (optional, DIAG2_WIND_CELLS) wind of the sweep: truth gust
%                    sigma, tau (the filter follows them with its usual +/-20%
%                    mismatch, P2D_EKF_MODEL, unless filter_gust = [sigma, tau]
%                    is given) and a linear drift of the mean wind, ramp
%                    [m/s^2], from t = 0, in a direction drawn per seed after
%                    all other draws (so they are unchanged)
%   Logged every d.log_dt, besides the P2D_RUN fields (x_true, x_hat and P_diag
%   hold the 18 Phase 2 states):
%     tilt_err     |theta_hat - theta| [rad]
%     aug_true     [S_zz; S_xz; S_yz] of the drawn gyro (3x1)
%     aug_hat, aug_sd  estimate and standard deviation of the extra states
%                  (3 x n, D3 only; empty otherwise)
%     t_sweep      start of the sweep before t_loss (Inf: none)
[p, pf, ramp] = wind_setup(p, cs);
q = p.proto2d;
q.log_dt = d.log_dt;
ix = p2d_ekf_index();
dt = p.sim.dt_filter;
nk = round(q.t_end/dt);
t_loss = p.outage.t_loss;
k_loss = round(t_loss/dt);
n_log = round(q.log_dt/dt);
nsub = q.n_sub;
amp = cs.amp;
rate = p.yaw.rate;
t_sweep = Inf;
if cs.pre_sweep
    t_sweep = t_loss - d.pre_sweep_periods*4*amp/rate;
end

% --- draws, in the order of P2D_RUN -----------------------------------------------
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
u_dir = stream_rand(rs, 1, 1);
ramp_dir = [cos(2*pi*u_dir); sin(2*pi*u_dir)];

ie = imu_draw_errors(p.imu, u_imu);
if cs.gyro_ideal
    ie.Sg = zeros(3);
end
tm = p2d_truth_model(p);
em = p2d_ekf_model(pf, u_drag, u_gust);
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
dT_end = p.imu.temp.dT;

% --- initial truth and estimate, as P2D_RUN ---------------------------------------
wbar = tm.wbar;
wg = q.gust.sigma*z_init(1:2);
beta = p.gnss.sigma_h*z_init(3:4);
xt = [zeros(4, 1); p2d_trim_tilt(wbar + wg, q.psi0, tm); q.psi0; wg];
fd = p2d_drag(rot2d(q.psi0).'*(-wbar - wg), tm.drag);
f_body = [fd/tm.m; -tm.g*sqrt(1 + xt(5:6).'*xt(5:6))];
[~, acc0] = p2d_imu(zeros(3, 1), f_body, ie, 0, zeros(3, 1), s_acc*z_init(5:6));
mag0 = wrap_pi(q.psi0 + p.mag.disturbance + s_mag*z_init(7));
gnss0 = xt(1:2) + beta + s_gnss*z_init(8:9);
[xh, P] = p2d_ekf_init(acc0, mag0, gnss0, em);
na = 0;
if cs.aug
    na = 3;
    xh = [xh; zeros(na, 1)];
    P = blkdiag(P, diag(d.aug_sig0.^2));
end
n = ix.n + na;

% --- logs ------------------------------------------------------------------------
nl = floor(nk/n_log) + 1;
r.t = (0:nl-1)*q.log_dt;
r.x_true = zeros(ix.n, nl);
r.x_hat = zeros(ix.n, nl);
r.P_diag = zeros(ix.n, nl);
r.ba_eff = zeros(2, nl);
r.tse = zeros(1, nl);
r.nse = zeros(1, nl);
r.fte = zeros(1, nl);
r.nees = zeros(1, nl);
r.tilt_err = zeros(1, nl);
r.aug_true = [ie.Sg(3, 3); ie.Sg(1, 3); ie.Sg(2, 3)];
r.aug_hat = zeros(na, nl);
r.aug_sd = zeros(na, nl);
ref = diag2_reference(0, q, policy, t_loss, amp, rate, t_sweep);
r = log_sample(r, 1, xt, xh, P, ref, f_body, beta, wbar, ie, 0, ix.n);
j = 1;

for k = 1:nk
    t0 = (k - 1)*dt;
    t1 = k*dt;
    ref = diag2_reference(t0, q, policy, t_loss, amp, rate, t_sweep);
    w_cmd = p2d_controller(xh(1:ix.n), ref, cm, em);
    [xt, f_body] = p2d_truth_step(xt, w_cmd, wbar + ramp*t0*ramp_dir, tm, Ngust(:, (k - 1)*nsub + (1:nsub)));
    dT = dT_end*min(max((t1 - t_loss)/p.outage.duration, 0), 1);
    [gyro, acc] = p2d_imu(w_cmd, f_body, ie, dT, s_gyro*Ngyro(:, k), s_acc*Nacc(:, k));
    beta = a_beta*beta + s_beta*Nbeta(:, k);

    if cs.aug
        [xh, P] = diag2_aug_predict(xh, P, gyro, em);
    else
        [xh, P] = p2d_ekf_predict(xh, P, gyro, em);
    end
    [h, H, Rm] = p2d_ekf_meas(xh(1:ix.n), em, 'accmag');
    H = [H, zeros(3, na)];
    if mod(k, em.mag_every) == 0
        mag = wrap_pi(xt(7) + p.mag.disturbance + s_mag*Nmag(k));
        [xh, P] = ekf_update(xh, P, [acc - h(1:2); wrap_pi(mag - h(3))], H, Rm);
    else
        [xh, P] = ekf_update(xh, P, acc - h(1:2), H(1:2, :), Rm(1:2, 1:2));
    end
    if k < k_loss && mod(k, em.gnss_every) == 0
        z = xt(1:2) + beta + s_gnss*Ngnss(:, k);
        [h, H, Rm] = p2d_ekf_meas(xh(1:ix.n), em, 'gnss');
        [xh, P] = ekf_update(xh, P, z - h, [H, zeros(2, na)], Rm);
    end
    if mod(k, n_log) == 0
        j = j + 1;
        ref = diag2_reference(t1, q, policy, t_loss, amp, rate, t_sweep);
        r = log_sample(r, j, xt, xh, P, ref, f_body, beta, wbar + ramp*t1*ramp_dir, ie, dT, ix.n);
    end
end

r.events.t_loss = t_loss;
r.events.yaw_start = min(t_sweep, t_loss);
r.events.yaw_triggers = [t_sweep(isfinite(t_sweep)), t_loss];
if strcmp(policy, 'fixed')
    r.events.yaw_triggers = t_sweep(isfinite(t_sweep));
end
r.events.retrodiction = [];
r.params.imu = ie;
r.params.u_drag = u_drag;
r.params.u_gust = u_gust;
r.params.D2_est = em.drag.D2;
r.params.gust_sigma_est = em.gust_sigma;
r.params.gust_tau_est = em.gust_tau;
r.params.gust_sigma = q.gust.sigma;
r.params.gust_tau = q.gust.tau;
r.params.ramp = ramp;
r.params.ramp_dir = ramp_dir;
r.params.amp = amp;
r.seed = seed;
r.policy = policy;
r.config = cs.name;
r.t_sweep = t_sweep;
jl = find(r.t >= t_loss - 1e-9, 1, 'first');
r.ba_resid_tloss = r.x_hat(ix.ba, jl) - r.ba_eff(:, jl);
end

function [p, pf, ramp] = wind_setup(p, cs)
% Truth wind of the sweep (cs.wind) in p, the filter's gust model in pf.
ramp = 0;
pf = p;
if ~isfield(cs, 'wind') || isempty(cs.wind)
    return;
end
p.proto2d.gust.sigma = cs.wind.sigma;
p.proto2d.gust.tau = cs.wind.tau;
ramp = cs.wind.ramp;
pf = p;
if ~isempty(cs.wind.filter_gust)
    pf.proto2d.gust.sigma = cs.wind.filter_gust(1);
    pf.proto2d.gust.tau = cs.wind.filter_gust(2);
end
end

function r = log_sample(r, j, xt, xh, P, ref, f_body, beta, wbar, ie, dT, n0)
% Truth, estimate and errors at log index j (the first n0 states as P2D_RUN).
ba = ie.ba0 + ie.ca*dT;
bg = ie.bg0 + ie.cg*dT;
sa = ie.Sa*f_body;
r.x_true(:, j) = [xt(1:7); ba(1:2); bg; wbar; xt(8:9); beta];
r.x_hat(:, j) = xh(1:n0);
r.P_diag(:, j) = diag(P(1:n0, 1:n0));
r.ba_eff(:, j) = ba(1:2) + sa(1:2);
e = xh(1:4) - xt(1:4);
r.tse(j) = norm(xt(1:2) - ref(1:2));
r.nse(j) = norm(e(1:2));
r.fte(j) = norm(xh(1:2) - ref(1:2));
r.nees(j) = e.'*(P(1:4, 1:4)\e);
r.tilt_err(j) = norm(xh(5:6) - xt(5:6));
if numel(xh) > n0
    r.aug_hat(:, j) = xh(n0 + 1:end);
    r.aug_sd(:, j) = sqrt(diag(P(n0 + 1:end, n0 + 1:end)));
end
end
