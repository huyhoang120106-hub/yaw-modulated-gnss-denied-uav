% TEST_WPG Script-based matlab.unittest tests for WP-G (experiments/wpg, estimator/wpg_*).
% Run: addpath('checks'); add_project_paths; runtests('tests/test_wpg.m')
% (GNU Octave: run('tests/test_wpg.m') after add_project_paths.)
% Each section is one test and uses only the variables defined above the first section.

root = add_project_paths();
addpath(fullfile(root, 'experiments', 'wpr'));
addpath(fullfile(root, 'experiments', 'wpg'));
p = params_default();
w = wpr_params(p);
g = wpg_params(p, w);
ix = wpr_index();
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
ws.t_eval = [5 10];
D = wpr_simulate(ps, ws, w.seeds(1));
E = wpg_estimators(D, ps, ws, g);
% Gusts off in the truth and in the estimator model
po = ps;
po.proto2d.gust.sigma = 0;
Do = wpr_simulate(po, ws, w.seeds(1));
Eo = wpg_estimators(Do, po, ws, g);
dm = D.em.drag;
vr = [-1.2; -3.4];

%% Settings cite a source; WP-R seeds; criterion thresholds
[untagged, n_values] = param_source_tags(fullfile(root, 'experiments', 'wpg', 'wpg_params.m'));
assert(isempty(untagged), strjoin(untagged, '; '));
assert(n_values >= 10);
assert(isequal(g.seeds, w.seeds) && isequal(g.t_eval, [60 120]));
assert(g.nees_frac_min == 0.9 && g.gap_max == 0.3 && g.err_red_min == 0.2);
assert(isequal(g.decide, {'G1', 'G2', 'G3'}));

%% Gust-averaged drag: no gust gives the drag at the mean; otherwise the sample mean
[f0, R0] = wpg_drag_ut(vr, zeros(2), dm);
assert(norm(f0 - p2d_drag(vr, dm)) < 1e-12*norm(f0) && norm(R0) <= 1e-24*norm(f0)^2);   % 0 to rounding (MATLAB: eps^2-level)
Sig = [0.8 0.2; 0.2 0.5];
[fb, Rg] = wpg_drag_ut(vr, Sig, dm);
rs = rand_stream(7);
Z = sqrtm(Sig)*stream_randn(rs, 2, 2e5);
F = zeros(2, size(Z, 2));
for j = 1:size(Z, 2)
    F(:, j) = p2d_drag(vr + Z(:, j), dm);
end
fm = mean(F, 2);
assert(norm(fb - fm) < 0.05*norm(fm - p2d_drag(vr, dm)) + 0.01);
assert(norm(fb - p2d_drag(vr, dm)) > 0.1);
assert(min(eig(Rg)) >= -1e-12);

%% Without the gust average, 23 states and no consider, WPG_STEP is WPR_EKF_STEP
[x0, P0] = wpr_init(D.z0{1}, D.z0{2}, D.z0{3}, D.em);
o = struct('gust_avg', false, 'tau_w', g.tau_w, 'consider', []);
[x1, P1] = wpg_step(x0, P0, D.gyro(:, 1), D.am(:, 1), [], D.em, o);
[x2, P2] = wpr_ekf_step(x0, P0, D.gyro(:, 1), D.am(:, 1), [], D.em);
assert(isequal(x1, x2) && isequal(P1, P2));

%% Gusts off in truth and model: G1 equals E0 to rounding
d = max(abs(Eo.G1.x(:) - Eo.E0.x(:)));
assert(d < 1e-8, sprintf('max |G1 - E0| = %g', d));
assert(max(abs(Eo.G1.Pd(:) - Eo.E0.Pd(:))) < 1e-8*max(abs(Eo.E0.Pd(:))));
assert(max(abs(E.G1.x(:) - E.E0.x(:))) > 1e-6);

%% The anchor is inert with an infinite reversion time
[x0, P0] = wpr_init(D.z0{1}, D.z0{2}, D.z0{3}, D.em);
J = [eye(ix.n); zeros(2, ix.n)];
J(24:25, ix.wbar) = eye(2);
o = struct('gust_avg', true, 'tau_w', Inf, 'consider', []);
[xa, Pa] = wpg_step(J*x0, J*P0*J.', D.gyro(:, 1), D.am(:, 1), [], D.em, o);
[xb, Pb] = wpg_step(x0, P0, D.gyro(:, 1), D.am(:, 1), [], D.em, o);
assert(norm(xa(1:23) - xb) < 1e-12 && norm(Pa(1:23, 1:23) - Pb, 'fro') < 1e-12*norm(Pb, 'fro'));
xs = J*x0;
xs(24:25) = x0(ix.wbar) + [1; -1];      % anchor off the mean-wind estimate
[xi, ~] = wpg_step(xs, J*P0*J.', D.gyro(:, 1), D.am(:, 1), [], D.em, o);
o.tau_w = 100;
[xc, ~] = wpg_step(xs, J*P0*J.', D.gyro(:, 1), D.am(:, 1), [], D.em, o);
assert(dot(xc(ix.wbar) - xi(ix.wbar), [1; -1]) > 0);      % pulled toward the anchor

%% Consider parameters keep their calibrated values: kd (G3), kd and c (G3c)
assert(all(all(E.G3.x(ix.kd, :) == 1)) && all(all(E.G3c.x(ix.kd, :) == 1)));
assert(all(all(E.G3c.x(ix.c, :) == 0)) && any(any(E.G3.x(ix.c, :) ~= 0)));
assert(all(E.G3.Pd(ix.kd(1), :) > 0));

%% The estimators read the sensor data only
Dn = D;
Dn.xt(:) = NaN;
Dn.pcrb.Ppp(:) = NaN;
En = wpg_estimators(Dn, ps, ws, g);
names = fieldnames(E);
for i = 1:numel(names)
    assert(isequal(En.(names{i}).x, E.(names{i}).x), names{i});
    assert(all(isfinite(E.(names{i}).x(:))), names{i});
end
