function r = p2d_run(p, policy, seed, cfg)
%P2D_RUN One closed-loop run of the Phase 2 2D prototype.
%   r = P2D_RUN(p, policy, seed, cfg): policy 'fixed' | 'oneway' | 'alternating'
%   (EXCITATION/YAW_POLICY, started at t_loss); cfg one of p.proto2d.configs
%   (cfg.gyro_scale NaN: IMU errors as drawn; a value: every gyro scale factor
%   set to it). One RAND_STREAM per run; its draws come in a fixed order, so the
%   same seed gives the same IMU errors, model errors, gust and sensor noise for
%   every policy and configuration (CLAUDE.md rule 4).
%
%   Truth (P2D_TRUTH_STEP) and estimator (P2D_EKF_*) are separate: the EKF and
%   the controller see only the sensors; the truth is read only for logging.
%   Before t_loss the EKF has GNSS; after it, accelerometer, gyro and
%   magnetometer. The temperature change grows linearly from 0 at t_loss to
%   p.imu.temp.dT at the end of the outage.
%
%   r (CLAUDE.md rule 7), logged every q.log_dt:
%     t                time [s]
%     x_true, x_hat    18 x n, filter-state order (P2D_EKF_INDEX); x_true(ba)
%                      is the drawn bias b0 + c dT, x_true(wbar) the mean wind
%     ba_eff           2 x n, truth effective bias: b0 + c dT + rows x, y of
%                      Sa f_body (what the filter's b_a converges to)
%     P_diag           18 x n
%     events           t_loss, yaw_start, yaw_triggers, retrodiction ([]: none in Phase 2)
%     params           draws of this run (IMU errors, drag and gust model factors)
%     seed, policy, config
%     tse, nse, fte    |p - p_ref|, |p_hat - p|, |p_hat - p_ref| [m]
%     nees             e' P^-1 e, e = [p_hat - p; v_hat - v] (4 dof)
%     ba_resid_tloss   b_a estimate minus ba_eff at t_loss (an output, CLAUDE.md)
q = p.proto2d;
ix = p2d_ekf_index();
dt = p.sim.dt_filter;
nk = round(q.t_end/dt);
t_loss = p.outage.t_loss;
k_loss = round(t_loss/dt);
n_log = round(q.log_dt/dt);
nsub = q.n_sub;

% --- draws, fixed order --------------------------------------------------------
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

ie = imu_draw_errors(p.imu, u_imu);
if ~isnan(cfg.gyro_scale)
    ie.Sg(1:4:9) = cfg.gyro_scale;
end
tm = p2d_truth_model(p);
em = p2d_ekf_model(p, u_drag, u_gust);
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
amp = p.yaw.amp;
rate = p.yaw.rate;
dT_end = p.imu.temp.dT;

% --- initial truth: hover at the origin, trimmed in the wind --------------------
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

% --- logs ----------------------------------------------------------------------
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
ref = p2d_reference(0, q, policy, t_loss, amp, rate);
r = log_sample(r, 1, xt, xh, P, ref, f_body, beta, wbar, ie, 0);
j = 1;

for k = 1:nk
    t0 = (k - 1)*dt;
    t1 = k*dt;
    ref = p2d_reference(t0, q, policy, t_loss, amp, rate);
    w_cmd = p2d_controller(xh, ref, cm, em);
    [xt, f_body] = p2d_truth_step(xt, w_cmd, wbar, tm, Ngust(:, (k - 1)*nsub + (1:nsub)));
    dT = dT_end*min(max((t1 - t_loss)/p.outage.duration, 0), 1);
    [gyro, acc] = p2d_imu(w_cmd, f_body, ie, dT, s_gyro*Ngyro(:, k), s_acc*Nacc(:, k));
    beta = a_beta*beta + s_beta*Nbeta(:, k);

    [xh, P] = p2d_ekf_predict(xh, P, gyro, em);
    if mod(k, em.mag_every) == 0
        mag = wrap_pi(xt(7) + p.mag.disturbance + s_mag*Nmag(k));
        [h, H, Rm] = p2d_ekf_meas(xh, em, 'accmag');
        [xh, P] = ekf_update(xh, P, [acc - h(1:2); wrap_pi(mag - h(3))], H, Rm);
    else
        [h, H, Rm] = p2d_ekf_meas(xh, em, 'accmag');
        [xh, P] = ekf_update(xh, P, acc - h(1:2), H(1:2, :), Rm(1:2, 1:2));
    end
    if k < k_loss && mod(k, em.gnss_every) == 0
        z = xt(1:2) + beta + s_gnss*Ngnss(:, k);
        [h, H, Rm] = p2d_ekf_meas(xh, em, 'gnss');
        [xh, P] = ekf_update(xh, P, z - h, H, Rm);
    end
    if mod(k, n_log) == 0
        j = j + 1;
        ref = p2d_reference(t1, q, policy, t_loss, amp, rate);
        r = log_sample(r, j, xt, xh, P, ref, f_body, beta, wbar, ie, dT);
    end
end

r.events.t_loss = t_loss;
r.events.yaw_start = t_loss;
r.events.yaw_triggers = t_loss;
if strcmp(policy, 'fixed')
    r.events.yaw_triggers = [];
end
r.events.retrodiction = [];
r.params.imu = ie;
r.params.u_drag = u_drag;
r.params.u_gust = u_gust;
r.params.D2_est = em.drag.D2;
r.params.gust_sigma_est = em.gust_sigma;
r.params.gust_tau_est = em.gust_tau;
r.seed = seed;
r.policy = policy;
r.config = cfg.name;
jl = find(r.t >= t_loss - 1e-9, 1, 'first');
r.ba_resid_tloss = r.x_hat(ix.ba, jl) - r.ba_eff(:, jl);

end

function r = log_sample(r, j, xt, xh, P, ref, f_body, beta, wbar, ie, dT)
% Truth, estimate and errors at log index j.
ba = ie.ba0 + ie.ca*dT;
bg = ie.bg0 + ie.cg*dT;
sa = ie.Sa*f_body;
r.x_true(:, j) = [xt(1:7); ba(1:2); bg; wbar; xt(8:9); beta];
r.x_hat(:, j) = xh;
r.P_diag(:, j) = diag(P);
r.ba_eff(:, j) = ba(1:2) + sa(1:2);
e = xh(1:4) - xt(1:4);
r.tse(j) = norm(xt(1:2) - ref(1:2));
r.nse(j) = norm(e(1:2));
r.fte(j) = norm(xh(1:2) - ref(1:2));
r.nees(j) = e.'*(P(1:4, 1:4)\e);
end
