% TEST_WPT2 Script-based matlab.unittest tests for WP-T2 (experiments/wpt2).
% Run: addpath('checks'); add_project_paths; runtests('tests/test_wpt2.m')
% (GNU Octave: run('tests/test_wpt2.m') after add_project_paths.)
% Each section is one test and uses only the variables defined above the first section.

root = add_project_paths();
for d = {'wpr', 'wpc', 'wpc2', 'wpc3', 'wpt', 'wpt2'}
    addpath(fullfile(root, 'experiments', d{1}));
end
p = params_default();
w = wpr_params(p);
t2 = wpt2_params(p, w);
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

%% Settings cite a source; seeds are disjoint from every earlier set; rank 292 of 300
[untagged, n_values] = param_source_tags(fullfile(root, 'experiments', 'wpt2', 'wpt2_params.m'));
assert(isempty(untagged), strjoin(untagged, '; '));
assert(n_values >= 10);
report = p.proto2d.mc.seed0 + (0:p.proto2d.mc.runs - 1);
c3 = wpc3_params(p, w);
earlier = [report, w.seeds, c3.c2.fresh_seeds, c3.fresh_seeds, t2.t.fresh_seeds];
assert(numel(t2.fresh_seeds) == 200 && isempty(intersect(t2.fresh_seeds, [earlier, t2.dev_seeds])));
assert(isequal(t2.dev_seeds, [t2.dev_old, t2.dev_new]) && isequal(t2.dev_old, w.seeds));
assert(all(ismember(t2.yaw_seeds, t2.dev_new)) && numel(t2.yaw_seeds) == 200);
assert(t2.rank == 292);

%% The rank is the smallest order statistic covering the 95% quantile with probability >= 0.95
n = 300;
k = 0:n;
pmf = exp(gammaln(n + 1) - gammaln(k + 1) - gammaln(n - k + 1) + k*log(0.95) + (n - k)*log(0.05));
[r, conf] = wpt2_rank(n, 0.95, 0.95);
assert(sum(pmf(1:r)) >= 0.95 && sum(pmf(1:r - 1)) < 0.95 && abs(conf - sum(pmf(1:r))) < 1e-12);

%% Scenario F: heading held at psi0 before t_loss, same position path, same post-loss heading
c2 = wpc2_params(p, w);
[pb, wb] = wpc2_scenario(p, w, c2, 'base');
[pf, wf] = wpc2_scenario(p, w, c2, 'F');
[ph, wh] = wpc2_scenario(p, w, c2, 'H1');
qb = pb.proto2d;
qf = pf.proto2d;
for tt = [0 7 15 22.5 31 44 49 55 59.9]
    a = wpr_reference(tt, qb, wb, pb.outage.t_loss);
    b = wpr_reference(tt, qf, wf, pf.outage.t_loss);
    assert(abs(b(7) - qf.psi0) < 1e-12 && b(8) == 0 && norm(a(1:6) - b(1:6)) < 1e-12);
end
a = wpr_reference(15, qb, wb, pb.outage.t_loss);
assert(abs(a(7) - qb.psi0) > 0.1);  % the base scenario turns during the figure-eight
for tt = [60 61.5 75 100 170]
    b = wpr_reference(tt, qf, wf, pf.outage.t_loss);
    h = wpr_reference(tt, ph.proto2d, wh, ph.outage.t_loss);
    assert(norm(b - h) < 1e-9);
end

%% E0r replays the in-loop E0 exactly; Ct estimates c and adds the tilt noise
[pc, wc, c3c] = wpt_cell(ps, ws, t2.t, t2.t.cells(strcmp({t2.t.cells.name}, 'G2_su150')));
D = wpr_simulate(pc, wc, seed);
E = wpc2_estimators(D, pc, wc, c3c.c2, {'A1', 'H4a', 'Ct', 'E0r'});
assert(isequal(E.E0r.x, D.e0.x) && isequal(E.E0r.Pd, D.e0.Pd));
assert(all(E.Ct.Pd(ix.c(1), :) > 0) && any(E.Ct.x(ix.c(1), :) ~= 0));
assert(all(all(E.A1.x(ix.c, :) == 0)) && all(all(E.H4a.Pd(ix.c, :) == 0)));
assert(max(abs(E.Ct.x(:) - E.E0r.x(:))) > 0 && max(abs(E.H4a.x(:) - E.A1.x(:))) > 0);
% the tilt noise adds covariance: Ct's tilt variance exceeds E0's after the outage
assert(sum(E.Ct.Pd(ix.th, end)) > sum(E.E0r.Pd(ix.th, end)));

%% Job order: sigma_u 1.5 development and fixed-heading runs first, then the rest
jobs = wpt2_jobs(t2);
assert(numel(jobs) == 21);
first = [t2.t.cells([jobs(1:6).cell]).sigma];
assert(all(abs(first - 1.5) < 1e-12) && all(strcmp({jobs(4:6).set}, 'fixed')));
assert(sum(strcmp({jobs.set}, 'fresh')) == 9 && sum(strcmp({jobs.set}, 'dev')) == 9);

%% The summary on synthetic runs: rank calibration, paired yaw comparison, attribution rule
% E0 error e; A1 = 2e and Ct = 2e in scenario H1 (the gap), H4a = e (tilt noise off
% removes it); in scenario F, A1 = E0 = e (yaw off removes it too).
ts = t2;
ts.dev_seeds = 1:60;
ts.fresh_seeds = 101:140;
ts.yaw_seeds = 1:60;
ts.rank = wpt2_rank(60, 0.95, 0.95);
tl = 60;
tt = 0:180;
sd = 1 + max(tt - tl, 0)/10;
sets = {ts.dev_seeds, ts.fresh_seeds, ts.yaw_seeds};
made = cell(1, 3);
for m = 1:3
    sds = sets{m};
    runs = struct([]);
    for s = 1:numel(sds)
        rs = rand_stream(sds(s));    % the same seed gives the same error in both scenarios
        e = [sd; sd].*stream_randn(rs, 2, numel(tt));
        z = zeros(ix.n - 2, numel(tt));
        Pp = reshape(kron(sd.^2, eye(2)), 2, 2, []);
        f2 = 2 - (m == 3);           % scenario F (m = 3): A1 = E0
        est = struct('E0', struct('x_hat', [e; z], 'Ppp', Pp), 'A1', struct('x_hat', [f2*e; z], 'Ppp', Pp), ...
            'H4a', struct('x_hat', [e; z], 'Ppp', Pp), 'Ct', struct('x_hat', [2*e; z], 'Ppp', Pp));
        r = struct('seed', sds(s), 't', tt, 't_loss', tl, 'x_true', zeros(ix.n, numel(tt)), 'est', est);
        if isempty(runs)
            runs = r;
        else
            runs(s) = r;
        end
    end
    made{m} = struct('runs', runs);
end
nc = numel(ts.t.cells);
fx = cell(1, nc);
for i = 1:nc
    if abs(ts.t.cells(i).sigma - 1.5) < 1e-12
        fx{i} = made{3};
    end
end
Rs = wpt2_summary(ts, repmat(made(1), 1, nc), repmat(made(2), 1, nc), fx);
assert(numel(Rs.T) == nc && Rs.T(1).S.calib_rank == ts.rank && Rs.T(1).S.dev_cover_all == 1);
y = Rs.yaw(2).A1;                   % G1: sweeps (A1 = 2e) against fixed (A1 = e)
assert(all(abs(y.red + 1) < 1e-12) && all(y.diff < 0) && all(y.red_ci(2, :) < 0));
y0 = Rs.yaw(2).E0;                  % E0 = e in both scenarios: no difference
assert(all(abs(y0.diff) < 1e-12));
g = Rs.diag(1);
assert(all(abs(g.gap.red - 0.5) < 1e-12) && all(g.gap_sig));
assert(isequal(g.removes, [true false true]));
assert(~isempty(strfind(g.conclusion, 'tilt noise')) && ~isempty(strfind(g.conclusion, 'yaw')));
