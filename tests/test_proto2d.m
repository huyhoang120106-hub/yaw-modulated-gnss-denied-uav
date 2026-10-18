% TEST_PROTO2D Script-based matlab.unittest tests for the Phase 2 2D prototype.
% Run: addpath('checks'); add_project_paths; runtests('tests/test_proto2d.m')
% (GNU Octave: run('tests/test_proto2d.m') after add_project_paths.)
% Each section is one test and uses only the variables defined above the first section.

p = params_default();
q = p.proto2d;
tm = p2d_truth_model(p);
em = p2d_ekf_model(p, [0.4; -0.7], [0.3; -0.2]);
ix = p2d_ekf_index();
% EKF state away from hover, for the Jacobian and update tests
x_ekf = [1; -2; 0.3; -0.4; 0.15; -0.05; 0.7; 0.05; -0.03; 0.004; -0.006; 0.002; ...
    5.5; 3.2; 0.8; -0.6; 0.4; -0.2];

%% Parameters of the 2D prototype
assert(abs(p.wind.L_u - 116.06) < 0.01);
assert(abs(q.gust.tau - p.wind.L_u/7) < 1e-12 && q.gust.sigma == p.wind.sigma_u);
assert(q.n_sub == 5 && q.t_end == 180 && q.t_gate == 60);
assert(q.gate.tse_ratio_min == 1.5 && q.gate.sg == 0.005);
assert(q.mc.runs == 200 && q.mc.dev_seed0 > q.mc.seed0 + q.mc.runs);
assert(isequal(q.policies, {'fixed', 'oneway', 'alternating'}));
assert(isnan(q.configs(1).gyro_scale) && q.configs(2).gyro_scale == q.gate.sg);

%% Yaw policies: fixed, one-way, alternating sweep
amp = pi;
rate = 30*pi/180;
T = 4*amp/rate;
[ps, ds] = yaw_policy('fixed', 7, 0.3, amp, rate);
assert(ps == 0.3 && ds == 0);
[ps, ds] = yaw_policy('oneway', 7, 0.3, amp, rate);
assert(abs(ps - (0.3 + 7*rate)) < 1e-12 && ds == rate);
[ps, ds] = yaw_policy('alternating', -1, 0.3, amp, rate);
assert(ps == 0.3 && ds == 0);
tt = (0:0.01:T - 0.01).';
psi = zeros(size(tt));
for i = 1:numel(tt)
    [psi(i), d] = yaw_policy('alternating', tt(i), 0.3, amp, rate);
    [p1, d1] = obs_yaw_profile(tt(i), 0.3, amp, rate);
    assert(abs(psi(i) - p1) < 1e-12 && d == d1);
end
assert(abs(max(psi) - (0.3 + amp)) < 1e-9 && abs(min(psi) - (0.3 - amp)) < 0.01);
% PLAN.md C1: zero mean of R(psi) over one period and zero net rotation.
assert(abs(mean(cos(psi))) < 1e-3 && abs(mean(sin(psi))) < 1e-3);
assert(abs(yaw_policy('alternating', T, 0.3, amp, rate) - 0.3) < 1e-9);

%% Gauss-Markov discretisation keeps the stationary variance and correlation time
[a, s] = gauss_markov_coeffs(0.1, 5, 2);
assert(abs(a - exp(-0.02)) < 1e-15 && abs(s^2 - 4*(1 - a^2)) < 1e-12);
rs = rand_stream(3);
z = stream_randn(rs, 1, 200000);
x = zeros(size(z));
x(1) = 2*z(1);
for k = 2:numel(z)
    x(k) = a*x(k - 1) + s*z(k);
end
assert(abs(std(x) - 2) < 0.1);
lag = 50;
c = mean(x(1:end - lag).*x(1 + lag:end))/var(x);
assert(abs(c - exp(-lag*0.1/5)) < 0.05);

%% Random stream: the same seed gives the same draws
r1 = rand_stream(11);
u1 = [stream_rand(r1, 3, 1); stream_randn(r1, 2, 1)];
r2 = rand_stream(11);
u2 = [stream_rand(r2, 3, 1); stream_randn(r2, 2, 1)];
assert(isequal(u1, u2) && all(u1(1:3) > 0 & u1(1:3) < 1));

%% Drag opposes the air-relative velocity; Jacobian and inverse
vr = [-5.2; 3.1];
[f, A] = p2d_drag(vr, tm.drag);
assert(f.'*vr < 0 && norm(f + tm.drag.D2*norm(vr)*vr) < 1e-12);
h = 1e-6;
An = zeros(2);
for i = 1:2
    d = zeros(2, 1);
    d(i) = h;
    An(:, i) = (p2d_drag(vr + d, tm.drag) - p2d_drag(vr - d, tm.drag))/(2*h);
end
assert(norm(A - An) < 1e-7);
assert(norm(p2d_drag_inverse(f, tm.drag, 20) - vr) < 1e-10);
dm = tm.drag;
dm.d0 = [0.3; -0.1];
dm.D1 = diag([1.2, 0.8]);
assert(norm(p2d_drag(p2d_drag_inverse(f, dm, 30), dm) - f) < 1e-10);

%% IMU errors stay within the datasheet bounds and enter as y = (I + S) x + b0 + c dT
u = linspace(-1, 1, 30).';
ie = imu_draw_errors(p.imu, u);
assert(isequal(ie.ba0, p.imu.acc.bias_bound*u(1:3)));
assert(all(abs(diag(ie.Sa)) <= p.imu.acc.scale_bound + 1e-15));
off = ~eye(3);
assert(all(abs(ie.Sg(off)) <= p.imu.gyro.cross_axis_bound + 1e-15));
assert(isequal(diag(ie.Sg), p.imu.gyro.scale_bound*u(22:24)));
assert(all(abs(ie.cg) <= p.imu.gyro.temp_coef_bound + 1e-15));
wb = [0.01; -0.02; 0.5];
fb = [1.1; -0.4; -9.9];
[gy, ac] = p2d_imu(wb, fb, ie, 1.5, zeros(3, 1), zeros(2, 1));
assert(norm(gy - ((eye(3) + ie.Sg)*wb + ie.bg0 + 1.5*ie.cg)) < 1e-15);
fa = (eye(3) + ie.Sa)*fb + ie.ba0 + 1.5*ie.ca;
assert(norm(ac - fa(1:2)) < 1e-15);
z0 = struct('ba0', zeros(3, 1), 'ca', zeros(3, 1), 'Sa', zeros(3), 'bg0', zeros(3, 1), ...
    'cg', zeros(3, 1), 'Sg', zeros(3));
[gy, ac] = p2d_imu(wb, fb, z0, 1.5, zeros(3, 1), zeros(2, 1));
assert(isequal(gy, wb) && isequal(ac, fb(1:2)));

%% Truth: the trimmed hover is an equilibrium, tilt balances the drag
w = tm.wbar;
th = p2d_trim_tilt(w, 0.4, tm);
x0 = [zeros(4, 1); th; 0.4; zeros(2, 1)];
[x1, fb] = p2d_truth_step(x0, zeros(3, 1), w, tm, zeros(2, tm.n_sub));
assert(norm(x1 - x0) < 1e-12);
assert(norm(tm.g*th + rot2d(0.4)*fb(1:2)) < 1e-12 && fb(3) < -tm.g);
assert(norm(th) > 0.1 && norm(th) < 0.4);
% Body rates: wx tilts the thrust toward body +y, wy toward body -x.
[x1, ~] = p2d_truth_step(x0, [0.1; 0; 0], w, tm, zeros(2, tm.n_sub));
assert(norm((x1(5:6) - th)/p.sim.dt_filter - rot2d(0.4)*[0; 0.1]) < 1e-12);
[x1, ~] = p2d_truth_step(x0, [0; 0.1; 0], w, tm, zeros(2, tm.n_sub));
assert(norm((x1(5:6) - th)/p.sim.dt_filter - rot2d(0.4)*[-0.1; 0]) < 1e-12);

%% EKF transition and measurement Jacobians match finite differences
x = x_ekf;
gyro = [0.02; -0.03; 0.45];
[~, ~, Phi] = p2d_ekf_predict(x, zeros(ix.n), gyro, em);
Fn = zeros(ix.n);
h = 1e-6;
for i = 1:ix.n
    d = zeros(ix.n, 1);
    d(i) = h;
    xp = p2d_ekf_predict(x + d, zeros(ix.n), gyro, em);
    xm = p2d_ekf_predict(x - d, zeros(ix.n), gyro, em);
    Fn(:, i) = (xp - xm)/(2*h);
end
% Phi = I + F dt; the state update also carries the 0.5 dt^2 acceleration term
% and the exact Gauss-Markov decay, both second order in dt.
assert(max(max(abs(Phi - Fn))) < 2*em.dt^2*20);
for kind = {'accmag', 'gnss'}
    [~, H] = p2d_ekf_meas(x, em, kind{1});
    Hn = zeros(size(H));
    for i = 1:ix.n
        d = zeros(ix.n, 1);
        d(i) = h;
        Hn(:, i) = (p2d_ekf_meas(x + d, em, kind{1}) - p2d_ekf_meas(x - d, em, kind{1}))/(2*h);
    end
    assert(norm(H - Hn) < 1e-7);
end

%% EKF update: Joseph form keeps P symmetric positive definite and reduces it
P = diag(linspace(0.1, 2, ix.n));
[~, H] = p2d_ekf_meas(x_ekf, em, 'accmag');
[x2, P2, nis] = ekf_update(x_ekf, P, [0.01; -0.02; 0.001], H, em.R_am);
assert(isequal(P2, P2.') && all(eig(P2) > 0) && trace(P2) < trace(P) && nis > 0);
assert(numel(x2) == ix.n);

%% Without GNSS, b_a is unobservable at fixed heading and observable with the sweep
% Observability Gramian of the EKF error model over one +/-180 deg sweep at hover
% in a constant wind (no gust, no GNSS states): the PLAN.md Phase 1 structure.
dt = em.dt;
keep = [ix.p, ix.v, ix.th, ix.psi, ix.ba, ix.bg, ix.wbar];
wbar = tm.wbar;
Tsw = 4*p.yaw.amp/p.yaw.rate;
nk = round(Tsw/(4*dt));
info = zeros(2, 1);
absolute = zeros(2, 1);
names = {'fixed', 'alternating'};
for pol = 1:2
    xs = zeros(ix.n, 1);
    xs(ix.psi) = q.psi0;
    xs(ix.wbar) = wbar;
    xs(ix.th) = p2d_trim_tilt(wbar, q.psi0, struct('g', em.g, 'm', em.m, 'drag', em.drag));
    W = zeros(numel(keep));
    Pk = eye(numel(keep));
    for k = 1:4*nk
        [~, psi_dot] = yaw_policy(names{pol}, (k - 1)*dt, q.psi0, p.yaw.amp, p.yaw.rate);
        [xs, ~, Phi] = p2d_ekf_predict(xs, zeros(ix.n), [0; 0; psi_dot], em);
        xs([ix.p, ix.v]) = 0;
        xs(ix.th) = p2d_trim_tilt(wbar, xs(ix.psi), struct('g', em.g, 'm', em.m, 'drag', em.drag));
        Pk = Phi(keep, keep)*Pk;
        if mod(k, 4) == 0
            [~, H] = p2d_ekf_meas(xs, em, 'accmag');
            Hk = H(:, keep)*Pk;
            W = W + Hk.'*(em.R_am\Hk);
        end
    end
    [V, E] = eig((W + W.')/2);
    e = diag(E);
    null_v = V(:, e < 1e-10*max(e));
    iba = find(ismember(keep, ix.ba));
    info(pol) = max(sqrt(sum(null_v(iba, :).^2, 2)));
    % absolute directions: position, and velocity + wind shifted together
    iv = find(ismember(keep, ix.v));
    iw = find(ismember(keep, ix.wbar));
    ip = find(ismember(keep, ix.p));
    dirs = zeros(numel(keep), 4);
    dirs(ip(1), 1) = 1;
    dirs(ip(2), 2) = 1;
    dirs([iv(1), iw(1)], 3) = 1/sqrt(2);
    dirs([iv(2), iw(2)], 4) = 1/sqrt(2);
    absolute(pol) = norm(W*dirs)/max(e);
end
assert(info(1) > 0.1, 'fixed heading: b_a should be in the unobservable space');
assert(info(2) < 1e-3, 'sweep: b_a should be observable');
assert(all(absolute < 1e-8), 'absolute position and wind should stay unobservable');

%% Closed loop: same seed and policy give the same run; policies share the noise before t_loss
p2 = p;
p2.outage.t_loss = 8;
p2.outage.duration = 4;
p2.proto2d.t_end = 12;
p2.proto2d.traj.t_start = 1;
p2.proto2d.traj.t_stop = 6;
p2.proto2d.traj.amp = 1;
cfg = p2.proto2d.configs(1);
ra = p2d_run(p2, 'alternating', 5, cfg);
rb = p2d_run(p2, 'alternating', 5, cfg);
rf = p2d_run(p2, 'fixed', 5, cfg);
assert(isequal(ra.x_true, rb.x_true) && isequal(ra.x_hat, rb.x_hat));
pre = ra.t < p2.outage.t_loss;
assert(isequal(ra.x_true(:, pre), rf.x_true(:, pre)) && isequal(ra.x_hat(:, pre), rf.x_hat(:, pre)));
assert(~isequal(ra.x_true(ix.psi, end), rf.x_true(ix.psi, end)));
assert(all(isfinite(ra.nees)) && all(ra.tse < 10));
assert(isequal(size(ra.x_true), [ix.n, numel(ra.t)]) && isequal(size(ra.P_diag), size(ra.x_hat)));
assert(ra.events.t_loss == 8 && isempty(ra.events.retrodiction) && isempty(rf.events.yaw_triggers));
assert(isfield(ra, 'seed') && ra.seed == 5 && isfield(ra.params, 'imu'));
