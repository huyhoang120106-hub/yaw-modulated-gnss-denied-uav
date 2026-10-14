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

%% Wind sweep: 24 cells in the documented order, effective drift rate of an OU cell
cells = diag2_wind_cells(p, d);
nr = numel(d.wind.ramp);
nou = numel(d.wind.ou_sigma)*numel(d.wind.ou_tau);
assert(numel(cells) == 2*nr + nou);
assert(all(strcmp({cells(1:nr).family}, 'ramp')) && all(strcmp({cells(1:nr).filter}, 'truth')));
assert(all(strcmp({cells(nr + (1:nou)).family}, 'ou')));
assert(all(strcmp({cells(nr + nou + (1:nr)).filter}, 'phase2')));
assert(isequal([cells(1:nr).r_eff], d.wind.ramp));
for c = 1:numel(cells)
    assert(cells(c).pre_sweep && isequal(cells(c).policies, {'fixed', 'alternating'}));
end
c = cells(nr + 1);
T = d.wind.T_eff;
assert(abs(c.r_eff - c.wind.sigma*sqrt(2*(1 - exp(-T/c.wind.tau)))/T) < 1e-15);
assert(isequal(cells(end).wind.filter_gust, [p.proto2d.gust.sigma, p.proto2d.gust.tau]));
assert(isempty(cells(1).wind.filter_gust) && cells(1).wind.sigma == 0);
assert(d.wind.ratio_req == p.proto2d.gate.tse_ratio_min);

%% Wind sweep: the Phase 2 wind without ramp reproduces D2; a ramp drifts the truth mean wind
dd = diag2_params(ps);
cs = dd.cases(3);
r2 = diag2_run(ps, dd, cs, 'alternating', 5);
cw = cs;
cw.wind = struct('sigma', ps.proto2d.gust.sigma, 'tau', ps.proto2d.gust.tau, 'ramp', 0, 'filter_gust', []);
rw = diag2_run(ps, dd, cw, 'alternating', 5);
assert(isequal(r2.x_true, rw.x_true) && isequal(r2.x_hat, rw.x_hat) && isequal(r2.tse, rw.tse));
cl = diag2_wind_cells(ps, dd);
c = cl(numel(dd.wind.ramp));
r = diag2_run(ps, dd, c, 'fixed', 5);
w = r.x_true(ix.wbar, :);
assert(max(max(abs(w - w(:, 1) - c.wind.ramp*r.t.*r.params.ramp_dir))) < 1e-12);
assert(abs(norm(r.params.ramp_dir) - 1) < 1e-14 && r.params.gust_sigma == 0 && r.params.gust_sigma_est == 0);
assert(isequal(r.params.imu.ba0, r2.params.imu.ba0) && isequal(r.params.u_drag, r2.params.u_drag));
r = diag2_run(ps, dd, cl(end), 'fixed', 5);
assert(abs(r.params.gust_sigma_est/ps.proto2d.gust.sigma - 1) <= ps.proto2d.est.gust_rel_error + 1e-12);

%% Wind sweep driver and summary on a tiny run: slim logs, ratio, analytic boundary
pt = ps;
pt.proto2d.t_gate = 2;
pt.proto2d.t_report = [1 2 4];
dd = diag2_params(pt);
dd.seeds = dd.seeds(1:3);
dd.boot_n = 200;
nr = numel(dd.wind.ramp);
res = diag2_wind_sweep(pt, dd, [1, nr + 1], '', false);
assert(isequal(res.idx, [1, nr + 1]) && size(res.cell(1).tse, 1) == 3 && size(res.cell(1).tse, 3) == 2);
r = diag2_run(pt, dd, res.cells(nr + 1), 'alternating', dd.seeds(2));
assert(isequal(res.cell(nr + 1).tse(2, :, 2), r.tse) && isequal(res.cell(nr + 1).tilt_err(2, :, 2), r.tilt_err));
s = diag2_wind_summary(res);
assert(numel(s.cell) == 2);
t = res.t - pt.outage.t_loss;
kg = find(t >= pt.proto2d.t_gate - 1e-9, 1, 'first');
e = s.cell(2);
Tf = res.cell(nr + 1).tse(:, kg, 1);
Ta = res.cell(nr + 1).tse(:, kg, 2);
assert(abs(e.ratio_gate - sqrt(mean(Tf.^2)/mean(Ta.^2))) < 1e-12);
assert(abs(e.ratio(2) - e.ratio_gate) < 1e-12 && all(e.ci_gate > 0));
F = sqrt(mean(res.cell(1).tse(:, kg, 1).^2));
assert(strcmp(e.ref, res.cells(1).name) && strcmp(s.cell(1).ref, res.cells(1).name));
assert(abs(e.dth_req - 2*F/(dd.wind.ratio_req*pt.g*pt.proto2d.t_gate^2)) < 1e-15);
assert(abs(e.r_star - pt.g*e.dth_req) < 1e-15 && e.r_star == s.cell(1).r_star);
assert(numel(s.boundary) == 1 && strcmp(s.boundary.filter, 'truth'));
