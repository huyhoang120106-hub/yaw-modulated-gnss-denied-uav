% TEST_WPT Script-based matlab.unittest tests for WP-T (experiments/wpt).
% Run: addpath('checks'); add_project_paths; runtests('tests/test_wpt.m')
% (GNU Octave: run('tests/test_wpt.m') after add_project_paths.)
% Each section is one test and uses only the variables defined above the first section.

root = add_project_paths();
for d = {'wpr', 'wpc', 'wpc2', 'wpc3', 'wpt'}
    addpath(fullfile(root, 'experiments', d{1}));
end
p = params_default();
w = wpr_params(p);
t = wpt_params(p, w);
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
ts = wpt_params(ps, ws);
seed = w.seeds(1);
cname = @(lev, sg) find(strcmp({ts.cells.level}, lev) & abs([ts.cells.sigma] - sg) < 1e-12);

%% Settings cite a source; 9 cells; fresh seeds are disjoint from every earlier seed set
[untagged, n_values] = param_source_tags(fullfile(root, 'experiments', 'wpt', 'wpt_params.m'));
assert(isempty(untagged), strjoin(untagged, '; '));
assert(n_values >= 10);
assert(numel(t.cells) == 9 && numel(unique({t.cells.name})) == 9);
assert(sum(strcmp({t.cells.level}, 'G2')) == 1 && t.cells(end).sigma == 1.5);
report = p.proto2d.mc.seed0 + (0:p.proto2d.mc.runs - 1);
c3 = wpc3_params(p, w);
earlier = [report, w.seeds, c3.c2.fresh_seeds, c3.fresh_seeds];
assert(numel(t.fresh_seeds) == 100 && isempty(intersect(t.fresh_seeds, earlier)));
assert(isequal(t.dev_seeds, w.seeds) && t.recal_rank == 50);
assert(isequal(t.c3.knots, [0 30 60 90 120]) && isequal(t.c3.widths, [5 15 30 50]));

%% The PCRB option and the G1 cell leave truth, E0 and H1 unchanged
D1 = wpr_simulate(ps, ws, seed);
[pc, wc] = wpt_cell(ps, ws, ts, ts.cells(cname('G1', p.proto2d.gust.sigma)));
assert(wc.no_pcrb && ~isfield(wc, 'lvl') && isequal(pc.imu, ps.imu));
D2 = wpr_simulate(pc, wc, seed);
assert(isequal(D1.xt, D2.xt) && isequal(D1.e0.x, D2.e0.x) && isequal(D1.gyro, D2.gyro) && isequal(D1.am, D2.am));
assert(all(isnan(D2.pcrb.Ppp(:))) && all(isfinite(D1.pcrb.Ppp(:))));

%% sigma_u sets the truth gust and the filter's gust model
[pa, ~] = wpt_cell(ps, ws, ts, ts.cells(cname('G1', 0.5)));
[pb, ~] = wpt_cell(ps, ws, ts, ts.cells(cname('G1', 2.5)));
assert(pa.proto2d.gust.sigma == 0.5 && pb.proto2d.gust.sigma == 2.5);
ea = p2d_ekf_model(pa, [0; 0], [0.5; 0]);
eb = p2d_ekf_model(pb, [0; 0], [0.5; 0]);
assert(abs(eb.gust_sigma/ea.gust_sigma - 5) < 1e-12 && ea.gust_tau == eb.gust_tau);
assert(abs(pa.proto2d.gust.tau - p.proto2d.gust.tau) < 1e-12);

%% G0: Gaussian turn-on biases from the same draws, no scale / cross-axis / thermal, own estimator model
D1 = wpr_simulate(ps, ws, seed);    % the default flight (each section sees only the preamble)
[p0, w0, c30] = wpt_cell(ps, ws, ts, ts.cells(cname('G0', 1.5)));
g0 = ts.s.imu(1);
assert(strcmp(g0.name, 'G0'));
D = wpr_simulate(p0, w0, seed);
rs = rand_stream(seed);
u = 2*stream_rand(rs, 30, 1) - 1;
zu = sqrt(2)*erfinv(u);
assert(norm(D.ie.bg0 - g0.sig0_bg*zu(16:18)) < 1e-15 && norm(D.ie.ba0 - g0.sig0_ba(:).*zu(1:3)) < 1e-15);
assert(all(D.ie.Sa(:) == 0) && all(D.ie.Sg(:) == 0) && all(D.ie.ca == 0) && all(D.ie.cg == 0));
assert(isequal(D.u_drag, D1.u_drag) && isequal(D.u_gust, D1.u_gust));
assert(all(D.xt(ix.s, :) == 0) && all(all(D.xt(ix.c, :) == 0)));
% the Gauss-Markov biases start at 0 and move
assert(norm(D.xt(ix.bg, 1) - D.ie.bg0) < 1e-15 && norm(D.xt(ix.ba, 1) - D.ie.ba0(1:2)) < 1e-15);
assert(norm(D.xt(ix.ba, end) - D.ie.ba0(1:2)) > 0 && norm(D.xt(ix.bg, end) - D.ie.bg0) > 0);
assert(D.em.sig0.s == 0 && D.em.sig0.c == 0 && D.em.sig0.bg == g0.sig0_bg && D.em.sig0.ba == g0.sig0_ba(1));
assert(abs(D.em.R_am(1, 1) - (g0.acc_noise^2/p.sim.dt_filter + p.proto2d.est.acc_model_sigma^2)) < 1e-12);
assert(abs(D.em.Qd(ix.bg(3), ix.bg(3)) - g0.bg_gm_q*p.sim.dt_filter) < 1e-20);
assert(abs(D.em.Qd(ix.ba(1), ix.ba(1)) - g0.ba_gm_q*p.sim.dt_filter) < 1e-20);
assert(c30.c2.c.qc == 0);

%% G2: gyro thermal drift on, no Gauss-Markov bias, estimator random walk of Phase 2
[p2, w2, c32] = wpt_cell(ps, ws, ts, ts.cells(cname('G2', 1.5)));
assert(w2.g1.gyro_thermal == 1 && w2.g1.bg_gm_sigma == 0 && w2.est.q_bg == p.proto2d.est.q_bg);
assert(c32.c2.c.qc > 0 && ~isfield(w2, 'lvl'));
Dg = wpr_simulate(p2, w2, seed);
rs = rand_stream(seed);
u = 2*stream_rand(rs, 30, 1) - 1;
assert(norm(Dg.ie.cg - p.imu.gyro.temp_coef_bound*u(19:21)) < 1e-15);
dT = p2.imu.temp.dT;
assert(norm(Dg.xt(ix.bg, end) - (Dg.ie.bg0 + Dg.ie.cg*dT)) < 1e-12);

%% Recalibration on the largest order statistic covers every development seed
% synthetic runs: error std grows with tau, A1 overconfident by 20 %
tl = 60;
tt = 0:180;
tau = max(tt - tl, 0);
sd = 1 + tau/10;
rs = rand_stream(7);
sets = {50, 100};
out = cell(1, 2);
for m = 1:2
    runs = struct([]);
    for s = 1:sets{m}
        e = [sd; sd].*stream_randn(rs, 2, numel(tt));
        r = struct('seed', s, 't', tt, 't_loss', tl, 'x_true', zeros(ix.n, numel(tt)));
        r.est.A1 = struct('x_hat', [e; zeros(ix.n - 2, numel(tt))], 'Ppp', reshape(kron((sd/1.2).^2, eye(2)), 2, 2, []));
        r.est.E0 = struct('x_hat', 2*r.est.A1.x_hat);
        if isempty(runs)
            runs = r;
        else
            runs(s) = r;
        end
    end
    out{m} = struct('runs', runs);
end
dev = out{1};
fresh = out{2};
cc = t.c3;
cc.fresh_seeds = 101:200;
S1 = wpc3_summary(dev, fresh, cc);
cc.calib_rank = t.recal_rank;
S2 = wpc3_summary(dev, fresh, cc);
assert(S1.calib_rank == 48 && S2.calib_rank == 50);
assert(all(S2.kreq >= S1.kreq) && sum(S2.k) >= sum(S1.k) && S2.dev_cover_all == 1);
for i = 1:numel(S2.tsafe)
    q = S2.tsafe(i);
    assert(q.p25 <= q.med && q.med <= q.p75 && numel(q.ts) == 100);
end
