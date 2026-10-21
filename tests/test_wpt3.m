% TEST_WPT3 Script-based matlab.unittest tests for WP-T3 (experiments/wpt3).
% Run: addpath('checks'); add_project_paths; runtests('tests/test_wpt3.m')
% (GNU Octave: run('tests/test_wpt3.m') after add_project_paths.)
% Each section is one test and uses only the variables defined above the first section.

root = add_project_paths();
for d = {'wpr', 'wpc', 'wpc2', 'wpc3', 'wpt', 'wpt2', 'wpt3'}
    addpath(fullfile(root, 'experiments', d{1}));
end
p = params_default();
w = wpr_params(p);
t3 = wpt3_params(p, w);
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
seed = w.seeds(1);
cellof = @(nm) t3.t2.t.cells(strcmp({t3.t2.t.cells.name}, nm));

%% Settings cite a source; rank 298 of 300; fresh seeds disjoint from every earlier set
[untagged, n_values] = param_source_tags(fullfile(root, 'experiments', 'wpt3', 'wpt3_params.m'));
assert(isempty(untagged), strjoin(untagged, '; '));
assert(n_values >= 10);
assert(t3.rank == 298);
report = p.proto2d.mc.seed0 + (0:p.proto2d.mc.runs - 1);
c3 = wpc3_params(p, w);
earlier = [report, t3.dev_seeds, c3.c2.fresh_seeds, c3.fresh_seeds, t3.t2.t.fresh_seeds, t3.t2.fresh_seeds];
assert(numel(t3.fresh_seeds) == 200 && isempty(intersect(t3.fresh_seeds, earlier)));
assert(isequal(t3.p1_seeds, t3.t2.yaw_seeds));

%% A1h: no tilt noise up to t_loss (= H4a there), A1's tilt noise after
[pc, wc, c3c] = wpt_cell(ps, ws, t3.t2.t, cellof('G2_su150'));
D = wpr_simulate(pc, wc, seed);
E = wpc2_estimators(D, pc, wc, c3c.c2, {'A1', 'A1h', 'H4a'});
jl = D.k_loss/D.n_log + 1;          % log column at t_loss
assert(isequal(E.A1h.x(:, 1:jl), E.H4a.x(:, 1:jl)) && isequal(E.A1h.Pd(:, 1:jl), E.H4a.Pd(:, 1:jl)));
assert(max(abs(E.A1h.x(:, end) - E.H4a.x(:, end))) > 0 && max(abs(E.A1h.x(:, end) - E.A1.x(:, end))) > 0);
assert(sum(E.A1h.Pd(ix.th, end)) > sum(E.H4a.Pd(ix.th, end)));
assert(all(all(E.A1h.x(ix.c, :) == 0)) && all(all(E.A1h.Pd(ix.c, :) == 0)));

%% G0: the tilt noise is zero, so A1h = A1 = E0
[p0, w0, c30] = wpt_cell(ps, ws, t3.t2.t, cellof('G0_su150'));
D0 = wpr_simulate(p0, w0, seed);
E0 = wpc2_estimators(D0, p0, w0, c30.c2, {'A1', 'A1h'});
assert(c30.c2.c.qc == 0 && isequal(E0.A1h.x, E0.A1.x) && isequal(E0.A1.x, D0.e0.x));

%% Jobs: Part 1 = G1, G2 at sigma_u 1.5; Part 2 reruns the G1/G2 development data only for A1h
j1 = wpt3_jobs(t3, 'p1');
assert(numel(j1) == 2 && all(strcmp({j1.set}, 'p1')));
assert(isequal(sort({t3.t2.t.cells([j1.cell]).name}), {'G1_su150', 'G2_su150'}));
jh = wpt3_jobs(t3, 'p2', 'A1h');
assert(sum(strcmp({jh.set}, 'dev')) == 5 && sum(strcmp({jh.set}, 'fresh')) == 9);
assert(~any(strcmp({t3.t2.t.cells([jh(strcmp({jh.set}, 'dev')).cell]).level}, 'G0')));
ja = wpt3_jobs(t3, 'p2', 'A1');
assert(numel(ja) == 9 && all(strcmp({ja.set}, 'fresh')));
