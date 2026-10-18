% TEST_WPC2 Script-based matlab.unittest tests for WP-C2 (experiments/wpc2).
% Run: addpath('checks'); add_project_paths; runtests('tests/test_wpc2.m')
% (GNU Octave: run('tests/test_wpc2.m') after add_project_paths.)
% Each section is one test and uses only the variables defined above the first section.

root = add_project_paths();
addpath(fullfile(root, 'experiments', 'wpr'));
addpath(fullfile(root, 'experiments', 'wpc'));
addpath(fullfile(root, 'experiments', 'wpc2'));
p = params_default();
w = wpr_params(p);
c2 = wpc2_params(p, w);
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
D = wpr_simulate(ps, ws, w.seeds(1));
E = wpc2_estimators(D, ps, ws, c2, {'A1', 'H2', 'H4a', 'H4b', 'H5'});

%% Settings cite a source; fresh seeds are disjoint from the development and report seeds
[untagged, n_values] = param_source_tags(fullfile(root, 'experiments', 'wpc2', 'wpc2_params.m'));
assert(isempty(untagged), strjoin(untagged, '; '));
assert(n_values >= 10);
report = p.proto2d.mc.seed0 + (0:p.proto2d.mc.runs - 1);
assert(isempty(intersect(c2.fresh_seeds, [c2.seeds, report])) && numel(c2.fresh_seeds) == 50);
assert(abs(c2.sweep_period - 24) < 1e-9 && abs(c2.chi2_2_95 + 2*log(0.05)) < 1e-8);

%% H1 sweeps before t_loss and leaves the post-loss heading unchanged; H3 doubles the GNSS phase
[p1, w1] = wpc2_scenario(p, w, c2, 'H1');
q = p.proto2d;
assert(abs(w1.pre_sweep_start - 12) < 1e-9);
r0 = wpr_reference(15, q, w, p.outage.t_loss);
r1 = wpr_reference(15, q, w1, p1.outage.t_loss);
assert(abs(r1(7) - (q.psi0 + 3*w.yaw_rate)) < 1e-9 && abs(r1(7) - r0(7)) > 0.1);
for t = [60 61.5 75 100 170]
    a = wpr_reference(t, q, w, p.outage.t_loss);
    b = wpr_reference(t, q, w1, p1.outage.t_loss);
    assert(norm(a - b) < 1e-9);
end
[p3, w3] = wpc2_scenario(p, w, c2, 'H3');
assert(p3.outage.t_loss == 120 && p3.proto2d.t_end == 240 && ~isfield(w3, 'pre_sweep_start'));

%% H2: the Dryden time constant reduces to the fixed one at the matching airspeed
[x0, P0] = wpr_init(D.z0{1}, D.z0{2}, D.z0{3}, D.em);
o = struct('no_c', true, 'qc', c2.c.qc, 'consider', [], 'gust_avg', false, 'oc', [], 'dryden', []);
R = rot2d(x0(ix.psi));
vr = R.'*(x0(ix.v) - x0(ix.wbar) - x0(ix.wg));
od = o;
od.dryden = [D.em.gust_tau*norm(vr), 0];
[xa, Pa] = wpc_step(x0, P0, D.gyro(:, 1), D.am(:, 1), [], D.em, o);
[xb, Pb] = wpc_step(x0, P0, D.gyro(:, 1), D.am(:, 1), [], D.em, od);
assert(norm(xa - xb) < 1e-12 && norm(Pa - Pb, 'fro') < 1e-12*norm(Pa, 'fro'));
od.dryden = c2.dryden;
[xc, ~] = wpc_step(x0, P0, D.gyro(:, 1), D.am(:, 1), [], D.em, od);
assert(norm(xc - xa) > 0);

%% Held states stay at their nominal values (c in all; s and kd in H5)
for nm = {'A1', 'H2', 'H4a', 'H5'}
    assert(all(all(E.(nm{1}).x(ix.c, :) == 0)) && all(all(E.(nm{1}).Pd(ix.c, :) == 0)), nm{1});
    assert(all(isfinite(E.(nm{1}).x(:))), nm{1});
end
% the UKF draws its sigma points by eigendecomposition when c has zero variance:
% c stays at 0 to rounding (std below 1e-6, against its prior 0.0115)
assert(max(max(abs(E.H4b.x(ix.c, :)))) < 1e-10 && max(max(abs(E.H4b.Pd(ix.c, :)))) < 1e-12);
assert(all(isfinite(E.H4b.x(:))));
assert(all(all(E.H5.x(ix.s, :) == 0)) && all(all(E.H5.x(ix.kd, :) == 1)) && all(E.H5.Pd(ix.kd(1), :) > 0));
assert(any(E.A1.x(ix.kd(1), :) ~= 1) && max(abs(E.H4a.x(:) - E.A1.x(:))) > 0);

%% Clopper-Pearson interval
ci = wpc2_cp(48, 50);
assert(abs(ci(1) - 0.8629) < 1e-3 && abs(ci(2) - 0.9951) < 1e-3);
ci = wpc2_cp(50, 50);
assert(abs(ci(1) - 0.9289) < 1e-3 && ci(2) == 1);

%% The variants read the sensor data only
Dn = D;
Dn.xt(:) = NaN;
Dn.xt_k(:) = NaN;
Dn.pcrb.Ppp(:) = NaN;
En = wpc2_estimators(Dn, ps, ws, c2, {'A1', 'H2', 'H4a', 'H4b', 'H5'});
names = fieldnames(E);
for i = 1:numel(names)
    assert(isequal(En.(names{i}).x, E.(names{i}).x), names{i});
end
