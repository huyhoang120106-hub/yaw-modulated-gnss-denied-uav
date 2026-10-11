function out = run_scenario(P, scen)
%RUN_SCENARIO Closed-loop GNSS-denied flight with one yaw policy.
%   out = RUN_SCENARIO(P, scen) flies the figure-eight in turbulent wind with
%   the yaw policy scen.yaw (see YAW_REFERENCE). Navigation uses only the IMU,
%   optical flow (body-frame velocity), altitude, magnetometer heading and the
%   rotor-drag model of the accelerometer. The controller runs on the estimate.
%
%   Order of one step k (time t_k):
%     1. wind and gyro sample at t_k
%     2. aiding updates (flow, altitude, heading)
%     3. control from the updated estimate
%     4. accelerometer sample with the applied thrust, drag update with that
%        sample (same time as the state), filter propagation
%     5. truth propagation to t_{k+1}
%
%   out holds time histories (columns = time) and the metrics of
%   COMPUTE_METRICS.

rng(P.sim.seed);
dt = P.sim.dt;
N = round(P.sim.T/dt);
g = P.g;
qp = P.quad;
ix = eskf_index();

ev_flow = max(1, round(1/(P.flow.rate*dt)));
ev_alt = max(1, round(1/(P.alt.rate*dt)));
ev_mag = max(1, round(1/(P.mag.rate*dt)));
ev_drag = max(1, round(1/(P.est.drag_rate*dt)));
R_flow = P.flow.noise^2*eye(2);
R_alt = P.alt.noise^2;
R_mag = P.mag.noise^2;
R_drag = (P.imu.acc_noise^2/dt + P.est.drag_model_noise^2)*eye(2);

% Truth initial state: hover at the start of the path with the commanded heading.
ref = lemniscate_reference(0, P.traj);
psi0 = yaw_reference(0, ref, scen.yaw);
X.p = ref.p;
X.v = zeros(3, 1);
X.R = euler_to_rot(0, 0, psi0);
X.omega = zeros(3, 1);
bg = P.imu.gyro_bias;
ba = P.imu.acc_bias;
W = dryden_init(P.wind, dt);
est = eskf_init(P, X);

% Logs.
L.t = (0:N-1)*dt;
L.p = zeros(3, N);  L.p_hat = zeros(3, N);  L.p_ref = zeros(3, N);
L.v = zeros(3, N);  L.v_hat = zeros(3, N);
L.eul = zeros(3, N);  L.eul_hat = zeros(3, N);  L.att_err = zeros(3, N);
L.psi_cmd = zeros(1, N);
L.bg = zeros(3, N);  L.bg_hat = zeros(3, N);
L.ba = zeros(3, N);  L.ba_hat = zeros(3, N);
L.wind = zeros(3, N);  L.w_hat = zeros(2, N);
L.sig = zeros(ix.n, N);
L.T = zeros(1, N);  L.tau = zeros(3, N);
L.flow_ok = false(1, N);
L.nis_flow = nan(1, N);  L.nis_drag = nan(1, N);

for k = 1:N
    t = L.t(k);
    [W, wind] = dryden_step(W);
    omega_m = X.omega + bg + P.imu.gyro_noise/sqrt(dt)*randn(3, 1);

    % --- Aiding measurements --------------------------------------------------
    flow_ok = isempty(P.flow.outage) || t < P.flow.outage(1) || t >= P.flow.outage(2);
    if flow_ok && mod(k-1, ev_flow) == 0
        y = X.R'*X.v;
        y = y(1:2) + P.flow.noise*randn(2, 1);
        [h, H] = meas_flow(est.x);
        [est, L.nis_flow(k)] = eskf_update(est, y - h, H, R_flow);
    end
    if mod(k-1, ev_alt) == 0
        y = X.p(3) + P.alt.noise*randn;
        [h, H] = meas_alt(est.x);
        est = eskf_update(est, y - h, H, R_alt);
    end
    if mod(k-1, ev_mag) == 0
        e = rot_to_euler(X.R);
        y = wrap_to_pi(e(3) + P.mag.noise*randn);
        [h, H] = meas_heading(est.x);
        est = eskf_update(est, wrap_to_pi(y - h), H, R_mag);
    end

    % --- Control on the estimate ----------------------------------------------
    ref = lemniscate_reference(t, P.traj);
    [psi_d, psi_dot_d] = yaw_reference(t, ref, scen.yaw);
    xc.p = est.x.p;
    xc.v = est.x.v;
    xc.R = est.x.R;
    xc.omega = omega_m - est.x.bg;
    xc.wind = [est.x.w; 0];
    [T, tau] = geometric_controller(xc, ref, psi_d, psi_dot_d, P);

    % --- Accelerometer with the applied thrust, filter propagation -----------
    a_true = quad_accel(X.R, X.v, T, wind, qp, g);
    acc_m = X.R'*(a_true + [0; 0; g]) + ba + P.imu.acc_noise/sqrt(dt)*randn(3, 1);

    % --- Log at t_k -----------------------------------------------------------
    L.p(:, k) = X.p;  L.p_hat(:, k) = est.x.p;  L.p_ref(:, k) = ref.p;
    L.v(:, k) = X.v;  L.v_hat(:, k) = est.x.v;
    L.eul(:, k) = rot_to_euler(X.R);  L.eul_hat(:, k) = rot_to_euler(est.x.R);
    L.att_err(:, k) = logm_so3(est.x.R'*X.R);
    L.psi_cmd(k) = psi_d;
    L.bg(:, k) = bg;  L.bg_hat(:, k) = est.x.bg;
    L.ba(:, k) = ba;  L.ba_hat(:, k) = est.x.ba;
    L.wind(:, k) = wind;  L.w_hat(:, k) = est.x.w;
    L.sig(:, k) = sqrt(diag(est.P));
    L.T(k) = T;  L.tau(:, k) = tau;
    L.flow_ok(k) = flow_ok;

    if mod(k-1, ev_drag) == 0
        [h, H] = meas_drag(est.x, est.drag);
        [est, L.nis_drag(k)] = eskf_update(est, acc_m(1:2) - h, H, R_drag);
    end
    est = eskf_propagate(est, omega_m, acc_m, dt);

    % --- Truth ----------------------------------------------------------------
    X = quad_step(X, T, tau, wind, qp, g, dt);
    bg = bg + P.imu.gyro_bias_rw*sqrt(dt)*randn(3, 1);
    ba = ba + P.imu.acc_bias_rw*sqrt(dt)*randn(3, 1);
end

out = L;
out.name = scen.name;
out.yaw = scen.yaw;
out.metrics = compute_metrics(out, P);
end
