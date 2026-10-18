% TEST_WPR Script-based matlab.unittest tests for WP-R (experiments/wpr, estimator/wpr_*,
% retrodiction/wpr_*).
% Run: addpath('checks'); add_project_paths; runtests('tests/test_wpr.m')
% (GNU Octave: run('tests/test_wpr.m') after add_project_paths.)
% Each section is one test and uses only the variables defined above the first section.

root = add_project_paths();
addpath(fullfile(root, 'experiments', 'wpr'));
p = params_default();
w = wpr_params(p);
ix = wpr_index();
% Short scenario: 10 s with GNSS (figure-eight 1-6 s, straight from 6 s), 10 s outage.
ps = p;
ps.outage.t_loss = 10;
ps.outage.duration = 10;
ps.proto2d.t_end = 20;
ps.proto2d.traj.t_start = 1;
ps.proto2d.traj.t_stop = 6;
ps.proto2d.traj.amp = 2;
ws = w;
ws.t_straight = 6;
ws.T_ramp = 2;
ws.t_eval = [5 10];
ws.e5_every = 5;
D = wpr_simulate(ps, ws, w.seeds(1));
E = wpr_estimators(D, ps, ws);
% A test point away from the trim (all coupling terms nonzero)
em = D.em;
x = zeros(ix.n, 1);
x(ix.v) = [5; 0.3];
x(ix.th) = [0.05; -0.02];
x(ix.psi) = 0.7;
x(ix.ba) = [0.1; -0.2];
x(ix.bg) = [0.02; -0.03; 0.05];
x(ix.wbar) = [6; 3.5];
x(ix.wg) = [0.4; -0.6];
x(ix.s) = 0.01;
x(ix.c) = [0.015; -0.01];
x(ix.kd) = [1.05; 0.93];
g = [0.01; -0.02; 0.5];
jl_eval = (D.k_loss + ws.t_eval/ps.sim.dt_filter)/D.n_log + 1;

%% Settings cite a source; seeds are the development seeds
[untagged, n_values] = param_source_tags(fullfile(root, 'experiments', 'wpr', 'wpr_params.m'));
assert(isempty(untagged), strjoin(untagged, '; '));
assert(n_values >= 30);
assert(numel(w.seeds) == 50 && w.seeds(1) == p.proto2d.mc.dev_seed0);
assert(isequal(w.t_eval, [60 120]) && w.useful_min == 0.2 && w.gap_max == 0.2);
assert(abs(w.gamma_off - sqrt(2)*0.05) < 1e-15);
assert(ix.n == 23 && isequal(ix.kd, 22:23) && numel(ix.world) == 5);

%% The transition and measurement Jacobians are those of the model
dt = em.dt;
Phi = wpr_jac(x, g, em);
Pn = zeros(ix.n);
for j = 1:ix.n
    xe = x;
    xe(j) = xe(j) + 1i*1e-20;
    Pn(:, j) = imag(wpr_fx(xe, g, em))/1e-20;
end
rows = [3:14, 19:23];               % position: dt^2/2 terms; gust, GNSS error: exact decay
assert(max(max(abs(Pn(rows, :) - Phi(rows, :)))) < 1e-12);
assert(max(max(abs(Pn(1:2, :) - Phi(1:2, :)))) < dt^2*10);
[h, H] = wpr_meas(x, em, 'accmag');
Hn = zeros(3, ix.n);
for j = 1:ix.n
    xe = x;
    xe(j) = xe(j) + 1i*1e-20;
    Hn(:, j) = imag(wpr_hx(xe, em))/1e-20;
end
assert(max(abs(Hn(:) - H(:))) < 1e-12 && norm(h - wpr_hx(x, em)) < 1e-14);

%% The vectorized Jacobians equal the single-point ones
X = [x, x + 0.01*(1:ix.n).', x - 0.02*cos(1:ix.n).'];
G = [g, g + 0.1, g - 0.2];
Pc = wpr_jac_cols(X, G, em);
[Zc, Hc, Rd] = wpr_meas_cols(X, em);
for j = 1:3
    assert(max(max(abs(Pc(:, :, j) - wpr_jac(X(:, j), G(:, j), em)))) < 1e-14);
    [h, H, Rm] = wpr_meas(X(:, j), em, 'accmag');
    assert(max(max(abs(Hc(:, :, j) - H))) < 1e-14 && norm(Zc(:, j) - h) < 1e-14);
    assert(norm(Rd(:, j) - diag(Rm)) < 1e-18);
end

%% Initialization: Phase 2 part unchanged, priors of the extra states
[x0, P0] = wpr_init(D.z0{1}, D.z0{2}, D.z0{3}, em);
[x18, P18] = p2d_ekf_init(D.z0{1}, D.z0{2}, D.z0{3}, em);
assert(isequal(x0(1:18), x18) && isequal(P0(1:18, 1:18), P18));
assert(isequal(x0(ix.kd), [1; 1]) && x0(ix.s) == 0 && isequal(x0(ix.c), [0; 0]));
assert(abs(P0(ix.kd(1), ix.kd(1)) - w.est.sig0_kd^2) < 1e-18 && abs(P0(ix.s, ix.s) - w.est.sig0_s^2) < 1e-18);

%% Consider states keep their estimate and a consistent covariance
[x0, P0] = wpr_init(D.z0{1}, D.z0{2}, D.z0{3}, em);
[x1, P1] = wpr_ekf_step(x0, P0, D.gyro(:, 1), D.am(:, 1), [], em, ix.ba);
[x2, P2] = wpr_ekf_step(x0, P0, D.gyro(:, 1), D.am(:, 1), [], em);
assert(isequal(x1(ix.ba), x0(ix.ba)) && any(x2(ix.ba) ~= x0(ix.ba)));
assert(trace(P1) >= trace(P2) && min(eig(P1)) > 0);

%% E1 keeps the current estimate of E0; the smoother changes the past
assert(E.E1.e1_diff == 0);
assert(isequal(E.E1.x, E.E0.x));
assert(max(abs(E.E1.past{2}(:) - E.E0.past{2}(:))) > 0);

%% The Gauss-Newton smoother lowers the MAP cost; converged is at least as low as 3 passes
k = D.nk;
j = k - D.k_loss + 1;
o3 = struct('mode', 'passes', 'passes', 3);
o5 = struct('mode', 'converge', 'max_iter', 10, 'tol', 1e-6, 'max_halving', 5);
[~, ~, i3] = wpr_gn_smoother(D.e0.x_loss, D.e0.P_loss, D.e0.Xf(:, 1:j), D.gyro(:, D.k_loss + 1:k), D.am(:, D.k_loss + 1:k), em, o3);
[X5, P5, i5] = wpr_gn_smoother(D.e0.x_loss, D.e0.P_loss, D.e0.Xf(:, 1:j), D.gyro(:, D.k_loss + 1:k), D.am(:, D.k_loss + 1:k), em, o5);
assert(i3.cost(end) < 1e-2*i3.cost(1) && i5.cost(end) <= i3.cost(end)*(1 + 1e-9));
assert(all(diff(i5.cost(2:end)) <= 0) && i5.iter <= 10);
assert(all(isfinite(X5(:))) && min(eig((P5 + P5.')/2)) > 0);

%% Every estimator runs on the data only: replacing the truth gives the same result
Dn = D;
Dn.xt(:) = NaN;
Dn.pcrb.Ppp(:) = NaN;
En = wpr_estimators(Dn, ps, ws);
names = fieldnames(E);
for i = 1:numel(names)
    assert(isequal(En.(names{i}).x, E.(names{i}).x), names{i});
    assert(all(isfinite(E.(names{i}).x(:))), names{i});
end

%% Retrodiction schedule: E2 and E3 trigger on the covariance, E5 every e5_every
assert(isequal(E.E5.runs_t, ws.e5_every*(1:floor(ps.outage.duration/ws.e5_every))));
assert(isnan(E.E2.t_trig) || (E.E2.t_trig >= ws.trigger_dt && all(ismember(ws.t_eval(ws.t_eval >= E.E2.t_trig), E.E2.runs_t))));
assert(isnan(E.E3.t_trig) || E.E3.runs_t(1) == E.E3.t_trig);
assert(isequal(E.E2.x(:, 1:D.k_loss/D.n_log + 1), E.E0.x(:, 1:D.k_loss/D.n_log + 1)));

%% The IEKF covariance maps back to EKF coordinates; it stays close to the EKF
T = eye(ix.n);
for i = 1:numel(ix.world)
    u = ix.world{i};
    T(u, ix.psi) = [x(u(2)); -x(u(1))];
end
A = randn(ix.n);
Pt = A*A.' + eye(ix.n);
assert(norm(wpr_iekf_cov(x, T*Pt*T.') - Pt, 'fro') < 1e-9*norm(Pt, 'fro'));
e0 = norm(E.E0.x(ix.p, end) - D.xt(ix.p, end));
assert(norm(E.E4.x(ix.p, end) - D.xt(ix.p, end)) < 2*e0 + 1);

%% With tiny covariance and process noise the UKF step is the model step
P = 1e-14*eye(ix.n);
emq = em;
emq.Qd = 1e-14*em.Qd;
[xu, Pu] = wpr_ukf_step(x, P, g, wpr_hx(wpr_fx(x, g, em), em), [], emq, w.ukf);
xf = wpr_fx(x, g, em);
assert(norm(xu - xf) < 1e-6 && all(isfinite(Pu(:))));

%% The path: Phase 2 before the straight line, smooth speed-up, sweeps after t_loss
q = p.proto2d;
r0 = wpr_reference(w.t_straight - 1e-9, q, w, p.outage.t_loss);
r1 = wpr_reference(w.t_straight, q, w, p.outage.t_loss);
assert(norm(r0(1:6) - r1(1:6)) < 1e-6);
r2 = wpr_reference(w.t_straight + w.T_ramp - 1e-9, q, w, p.outage.t_loss);
r3 = wpr_reference(w.t_straight + w.T_ramp, q, w, p.outage.t_loss);
assert(norm(r2(1:6) - r3(1:6)) < 1e-6 && abs(r3(3) - w.V) < 1e-12 && r3(4) == 0);
r4 = wpr_reference(p.outage.t_loss + 3, q, w, p.outage.t_loss);
assert(abs(r4(7) - q.psi0 - 3*w.yaw_rate) < 1e-12 && abs(r4(3) - w.V) < 1e-12);

%% Same seed, same data; the PCRB covariance is positive
D2 = wpr_simulate(ps, ws, w.seeds(1));
assert(isequal(D2.gyro, D.gyro) && isequal(D2.am, D.am));
for jj = jl_eval
    assert(min(eig(D.pcrb.Ppp(:, :, jj))) > 0);
end
