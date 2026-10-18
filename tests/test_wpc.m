% TEST_WPC Script-based matlab.unittest tests for WP-C (experiments/wpc, estimator/wpc_*).
% Run: addpath('checks'); add_project_paths; runtests('tests/test_wpc.m')
% (GNU Octave: run('tests/test_wpc.m') after add_project_paths.)
% Each section is one test and uses only the variables defined above the first section.

root = add_project_paths();
addpath(fullfile(root, 'experiments', 'wpr'));
addpath(fullfile(root, 'experiments', 'wpc'));
p = params_default();
w = wpr_params(p);
c = wpc_params(p, w);
ix = wpr_index();
tx = wpc_tm_index();
% Short scenario as TEST_WPR: 10 s with GNSS, 10 s outage.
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
D = wpr_simulate(ps, ws, w.seeds(1));
B = wpc_tm_pcrb(D, ps, ws);
E = wpc_estimators(D, ps, ws, c);
em = D.em;
ie = D.ie;
tm = struct('dt', em.dt, 'g', em.g, 'm', em.m, 'drag', em.drag);
tm.gust_a = gauss_markov_coeffs(em.dt, ps.proto2d.gust.tau, ps.proto2d.gust.sigma);
tm.beta_a = gauss_markov_coeffs(em.dt, ps.gnss.gm_tau, ps.gnss.sigma_h);
tm.gm_a = gauss_markov_coeffs(em.dt, ws.g1.bg_gm_tau, ws.g1.bg_gm_sigma);
tr = @(x23) [x23(ix.p); x23(ix.v); x23(ix.th); x23(ix.psi); x23(ix.wbar); x23(ix.wg); x23(ix.beta); ...
    ie.ba0(1:2); ie.ca(1:2); reshape(ie.Sa(1:2, :), 6, 1); ie.bg0; x23(ix.bg) - ie.bg0; ie.Sg(:); x23(ix.kd)];

%% Settings cite a source; seeds and thresholds as WP-G
[untagged, n_values] = param_source_tags(fullfile(root, 'experiments', 'wpc', 'wpc_params.m'));
assert(isempty(untagged), strjoin(untagged, '; '));
assert(n_values >= 10);
assert(isequal(c.seeds, w.seeds) && c.gap_max == 0.3 && c.nees_frac_min == 0.9 && c.err_red_min == 0.2);
assert(abs(c.T_leg - 12) < 1e-9 && abs(c.qc - w.est.sig0_c^2*12) < 1e-15);

%% The truth-model accelerometer reproduces the recorded one to the white noise
k = 50:D.nk;
dT = ps.imu.temp.dT*min(max((k*em.dt - ps.outage.t_loss)/ps.outage.duration, 0), 1);
r = zeros(2, numel(k));
for j = 1:numel(k)
    z = wpc_tm_hx(tr(D.xt_k(:, k(j))), dT(j), tm);
    r(:, j) = D.am(1:2, k(j)) - z(1:2);
end
sw = ps.imu.acc.noise_density/sqrt(em.dt);
assert(all(abs(mean(r, 2)) < 0.1*sw) && all(abs(std(r, 0, 2)/sw - 1) < 0.05));

%% With the IMU errors zero the truth-model accelerometer is the estimator's
x23 = D.xt_k(:, 100);
x40 = tr(x23);
x40([tx.ca, tx.Sa]) = 0;
x40(tx.ba0) = x23(ix.ba);
z = wpc_tm_hx(x40, 0, tm);
assert(norm(z - wpr_hx(x23, em)) < 1e-12);

%% The truth-model PCRB is positive and grows after t_loss
jl = D.k_loss/D.n_log + 1;
assert(all(B.Pd(:) >= 0) && min(eig(B.Ppp(:, :, end))) > 0);
assert(trace(B.Ppp(:, :, end)) > 4*trace(B.Ppp(:, :, jl)));

%% E0's Jacobians already keep the analytic null space (position, velocity-wind offset)
x = D.e0.Xf(:, end);
Phi = wpr_jac(x, D.gyro(:, end), em);
[~, H] = wpr_meas(x, em, 'accmag');
N0 = wpc_null(3);
N1 = wpc_null(3 + em.dt);
assert(norm(Phi*N0 - N1, 'fro') < 1e-12 && norm(H*N1, 'fro') < 1e-12);

%% A1 holds c at 0 with zero variance; without the options WPC_STEP is WPR_EKF_STEP
assert(all(all(E.A1.x(ix.c, :) == 0)) && all(all(E.A1.Pd(ix.c, :) == 0)));
assert(all(all(E.A2.x(ix.kd, :) == 1)));
[x0, P0] = wpr_init(D.z0{1}, D.z0{2}, D.z0{3}, em);
o = struct('no_c', false, 'qc', 0, 'consider', [], 'gust_avg', false, 'oc', []);
[x1, P1] = wpc_step(x0, P0, D.gyro(:, 1), D.am(:, 1), [], em, o);
[x2, P2] = wpr_ekf_step(x0, P0, D.gyro(:, 1), D.am(:, 1), [], em);
assert(isequal(x1, x2) && isequal(P1, P2));

%% The OC variants equal their bases to rounding (corrections at rounding level)
for nm = {'A1', 'A2', 'A3'}
    a = E.(nm{1});
    b = E.([nm{1} 'oc']);
    assert(max(b.dc) < 1e-12, nm{1});
    assert(max(abs(a.x(:) - b.x(:))) < 1e-6*max(1, max(abs(a.x(:)))), nm{1});
end

%% The estimators read the sensor data only
Dn = D;
Dn.xt(:) = NaN;
Dn.xt_k(:) = NaN;
Dn.pcrb.Ppp(:) = NaN;
En = wpc_estimators(Dn, ps, ws, c);
names = fieldnames(E);
for i = 1:numel(names)
    assert(isequal(En.(names{i}).x, E.(names{i}).x), names{i});
end
