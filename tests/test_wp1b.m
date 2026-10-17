% TEST_WP1B Script-based matlab.unittest tests for WP1b, position PCRB (analysis/wp1b_*).
% Run: addpath('checks'); add_project_paths; runtests('tests/test_wp1b.m')
% (GNU Octave: run('tests/test_wp1b.m') after add_project_paths.)
% Each section is one test and uses only the variables defined above the first section.

root = add_project_paths();
p = params_default();
w = wp1b_params(p);
b = w.b;
m = bnd_model_params(p, b);
% Short grid for the recursion tests: 6 s of GNSS, 6 s of outage (as TEST_BND).
bs = b;
bs.t_loss = 6;
bs.t_lead = 2;
bs.T_metric = 3;
bs.T_drift = [3 6];
bs.T_end = 6;
hov = struct('traj', 'hover', 'heading', 'fixed', 'T_sweep', 0, 'angle', 0);
nom = bnd_nominal(p, bs, hov, m);
lin = bnd_linearize(nom, m, bs);

%% Settings cite a source; criterion values as in decision_criterion_wp1b.md
[untagged, n_values] = param_source_tags(fullfile(root, 'analysis', 'wp1b_params.m'));
assert(isempty(untagged), strjoin(untagged, '; '));
assert(n_values >= 15);
assert(w.class.strong == 15 && w.class.useful == 30 && w.T_class == 60 && isequal(w.T_report, [60 120]));
assert(isequal(w.qbg_scale, [1 0.25 0.1]) && isequal(w.range, [0 100 300 1000]));
assert(isequal(w.uplink_sigma, [0.2 0.5 1.0]));
q_bg = p.imu.gyro.temp_coef_bound/sqrt(3)*p.imu.temp.dT/sqrt(p.outage.duration);
assert(abs(b.q_bg - q_bg) < 1e-15);
assert(abs(b.q_bg*sqrt(p.outage.duration) - p.imu.gyro.temp_coef_bound*p.imu.temp.dT/sqrt(3)) < 1e-15);

%% Range model: zero at the station, grows with distance, bounded by twice the resolved gust variance
[v0, s0] = wp1b_uplink_range(w, 0);
assert(v0 == 0 && s0 == 0);
s = zeros(size(w.range));
v = zeros(size(w.range));
for i = 1:numel(w.range)
    [v(i), s(i)] = wp1b_uplink_range(w, w.range(i));
end
assert(all(diff(s) > 0));
lf = b.gust_sigma(1)^2*(2/pi)*atan(2*pi*b.uplink_fc*b.gust_tau(1));
assert(all(s.^2 < 2*lf));
[~, s_far] = wp1b_uplink_range(w, 1e7);
assert(abs(s_far^2 - 2*lf) < 1e-3*lf);
assert(all(abs(v - s.^2*2*w.range_tau/w.uplink_dt) < 1e-12*max(v)));

%% Extra uplink variance 0 reproduces WP1; more noise or more gyro drift never helps
o = bnd_opt(bs, 'uplink', 0.5);
r1 = bnd_pcrb(lin, nom, bs, o);
o0 = o;
o0 = rmfield(o0, 'uplink_extra_var');
o0.uplink_extra_var = 0;
r0 = bnd_pcrb(lin, nom, bs, o0);
assert(isequal(r0.P_diag, r1.P_diag));
o2 = o;
o2.uplink_extra_var = wp1b_uplink_range(w, 300);
s1 = bnd_summary(r1, nom, bs);
s2 = bnd_summary(bnd_pcrb(lin, nom, bs, o2), nom, bs);
assert(all(s2.pos >= s1.pos*(1 - 1e-9)));
bq = bs;
bq.q_bg = 0.1*bs.q_bg;
sq = bnd_summary(bnd_pcrb(lin, nom, bq, bnd_opt(bq)), nom, bq);
sb = bnd_summary(bnd_pcrb(lin, nom, bs, bnd_opt(bs)), nom, bs);
assert(all(sq.pos <= sb.pos*(1 + 1e-9)) && sq.metric(1) <= sb.metric(1)*(1 + 1e-9));

%% Class: thresholds of the criterion and the feasibility rule
f.ok = true;
assert(strcmp(wp1b_class(15, f, w), 'STRONG') && strcmp(wp1b_class(15.01, f, w), 'USEFUL'));
assert(strcmp(wp1b_class(30, f, w), 'USEFUL') && strcmp(wp1b_class(30.01, f, w), 'WEAK'));
f.ok = false;
[cls, base] = wp1b_class(10, f, w);
assert(strcmp(cls, 'USEFUL') && strcmp(base, 'STRONG'));

%% Trajectory rule: the kept circle is feasible and the faster one on the grid is not
ws = w;
ws.traj_V = [4.5 4];
ws.traj_R = 20;
[sel, grid] = wp1b_select_traj(p, ws, m, 'circle');
assert(~isempty(sel) && sel.feas.ok && sel.feas.bank <= b.feas.bank);
assert(sel.V == 4 && sel.R == 20 && ~grid(1, 1).ok);
