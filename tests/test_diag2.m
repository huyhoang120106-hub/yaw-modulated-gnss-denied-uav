% TEST_DIAG2 Script-based matlab.unittest tests for experiments/diagnostics_gate2.
% Run: addpath('checks'); add_project_paths; runtests('tests/test_diag2.m')
% (GNU Octave: run('tests/test_diag2.m') after add_project_paths.)
% Each section is one test and uses only the variables defined above the first section.

root = add_project_paths();
diag_dir = fullfile(root, 'experiments', 'diagnostics_gate2');
addpath(diag_dir);
p = params_default();
d = diag2_params(p);
ix = p2d_ekf_index();
% Short scenario for closed-loop tests: 8 s with GNSS, 4 s outage.
ps = p;
ps.outage.t_loss = 8;
ps.outage.duration = 4;
ps.proto2d.t_end = 12;
ps.proto2d.traj.t_start = 1;
ps.proto2d.traj.t_stop = 6;
ps.proto2d.traj.amp = 1;

%% Diagnostic settings cite a source and leave Gate 2 untouched
[untagged, n_values] = param_source_tags(fullfile(diag_dir, 'diag2_params.m'));
assert(isempty(untagged), strjoin(untagged, '; '));
assert(n_values >= 10);
assert(numel(d.seeds) == 50 && d.seeds(1) == p.proto2d.mc.dev_seed0);
report = p.proto2d.mc.seed0 + (0:p.proto2d.mc.runs - 1);
assert(isempty(intersect(d.seeds, report)));
assert(isequal({d.cases.name}, {'D0', 'D1', 'D2', 'D3', 'D4a', 'D4b'}));
assert(abs(d.cases(5).amp - pi/2) < 1e-12 && abs(d.cases(6).amp - pi/4) < 1e-12);
assert(all([d.cases(1:4).amp] == p.yaw.amp));

%% The sweep before t_loss ends at psi0 and leaves the position reference alone
q = p.proto2d;
amp = p.yaw.amp;
rate = p.yaw.rate;
t_loss = p.outage.t_loss;
t_sweep = t_loss - d.pre_sweep_periods*4*amp/rate;
assert(t_sweep > q.traj.t_start);
for t = [0, t_sweep - 0.1, t_sweep + 3, 30, t_loss - 1e-6, t_loss, t_loss + 7]
    r0 = p2d_reference(t, q, 'alternating', t_loss, amp, rate);
    r1 = diag2_reference(t, q, 'alternating', t_loss, amp, rate, t_sweep);
    assert(isequal(r0(1:6), r1(1:6)));
    if t >= t_sweep && t < t_loss
        assert(abs(r1(7) - yaw_policy('alternating', t - t_sweep, q.psi0, amp, rate)) < 1e-12);
    else
        assert(isequal(r0, r1));
    end
end
r_end = diag2_reference(t_loss - 1e-9, q, 'fixed', t_loss, amp, rate, t_sweep);
assert(abs(r_end(7) - q.psi0) < 1e-6);

%% D3 time update: zero extra states give the Phase 2 update; Jacobian by finite differences
em = p2d_ekf_model(p, [0.4; -0.7], [0.3; -0.2]);
x18 = [1; -2; 0.3; -0.4; 0.15; -0.05; 0.7; 0.05; -0.03; 0.004; -0.006; 0.002; ...
    5.5; 3.2; 0.8; -0.6; 0.4; -0.2];
gyro = [0.02; -0.03; 0.45];
P18 = diag(linspace(0.1, 2, ix.n));
[xa, Pa] = diag2_aug_predict([x18; 0; 0; 0], blkdiag(P18, 1e-4*eye(3)), gyro, em);
[xb, Pb] = p2d_ekf_predict(x18, P18, gyro, em);
assert(norm(xa(1:ix.n) - xb) < 1e-14 && isequal(xa(ix.n + 1:end), zeros(3, 1)));
xs = [x18; 0.012; -0.015; 0.009];
[~, ~, Phi] = diag2_aug_predict(xs, zeros(21), gyro, em);
Fn = zeros(21);
h = 1e-6;
for i = 1:21
    e = zeros(21, 1);
    e(i) = h;
    Fn(:, i) = (diag2_aug_predict(xs + e, zeros(21), gyro, em) - ...
        diag2_aug_predict(xs - e, zeros(21), gyro, em))/(2*h);
end
% Phi = I + F dt; the state update carries second-order terms in dt
% (0.5 dt^2 acceleration, exact Gauss-Markov decay, products s*r and c*r).
assert(max(max(abs(Phi - Fn))) < 2*em.dt^2*20);

%% Case D0 reproduces the Phase 2 run (configuration main)
dd = diag2_params(ps);
dd.log_dt = ps.proto2d.log_dt;
r0 = p2d_run(ps, 'alternating', 5, ps.proto2d.configs(1));
r1 = diag2_run(ps, dd, dd.cases(1), 'alternating', 5);
assert(isequal(r0.t, r1.t) && isequal(r0.x_true, r1.x_true) && isequal(r0.x_hat, r1.x_hat));
assert(isequal(r0.tse, r1.tse) && isequal(r0.nees, r1.nees));
assert(isempty(r1.aug_hat) && isinf(r1.t_sweep));

%% D1 zeroes the gyro geometry; D3 logs the extra states against their truth
dd = diag2_params(ps);
r1 = diag2_run(ps, dd, dd.cases(2), 'fixed', 5);
assert(isequal(r1.params.imu.Sg, zeros(3)) && isequal(r1.aug_true, zeros(3, 1)));
r0 = diag2_run(ps, dd, dd.cases(1), 'fixed', 5);
assert(isequal(r0.params.imu.ba0, r1.params.imu.ba0) && ~isequal(r0.x_true, r1.x_true));
r3 = diag2_run(ps, dd, dd.cases(4), 'alternating', 5);
Sg = r3.params.imu.Sg;
assert(isequal(r3.aug_true, [Sg(3, 3); Sg(1, 3); Sg(2, 3)]));
assert(isequal(size(r3.aug_hat), [3, numel(r3.t)]) && all(isfinite(r3.aug_hat(:))));
assert(all(r3.aug_sd(:, end) <= d.aug_sig0 + 1e-12));
assert(all(isfinite(r3.nees)) && all(r3.tilt_err >= 0));
