% TEST_WP1BS Script-based matlab.unittest tests for WP1b-sourced (analysis/wp1bs_*).
% Run: addpath('checks'); add_project_paths; runtests('tests/test_wp1bs.m')
% (GNU Octave: run('tests/test_wp1bs.m') after add_project_paths.)
% Each section is one test and uses only the variables defined above the first section.

root = add_project_paths();
p = params_default();
s = wp1bs_params(p);
b = s.w.b;
I = bnd_index();
% Short grid for the recursion tests: 6 s of GNSS, 6 s of outage (as TEST_BND).
bs = b;
bs.t_loss = 6;
bs.t_lead = 2;
bs.T_metric = 3;
bs.T_drift = [3 6];
bs.T_end = 6;
hov = struct('traj', 'hover', 'heading', 'fixed', 'T_sweep', 0, 'angle', 0);
m1 = wp1bs_model_params(p, bs, s.plat(1));
nom = bnd_nominal(p, bs, hov, m1);
lin = bnd_linearize(nom, m1, bs);
g = s.imu;
o = bnd_opt(bs);
r1 = wp1bs_pcrb(lin, nom, bs, o, g(3), []);

%% Every value cites a source; the sourced numbers are those of the cited files
[untagged, n_values] = param_source_tags(fullfile(root, 'analysis', 'wp1bs_params.m'));
assert(isempty(untagged), strjoin(untagged, '; '));
assert(n_values >= 60);
assert(isequal({g.name}, {'G0', 'G1', 'G2'}) && isequal({s.plat.name}, {'P1', 'P2', 'P3'}));
assert(abs(g(1).gyro_density - 2*35/3600/180*pi) < 1e-18);
assert(abs(sqrt(g(1).bg_gm_q) - 2*4/3600/180*pi) < 1e-18 && g(1).bg_gm_tau == 1000);
assert(abs(g(1).sig0_bg - 0.5/180*pi) < 1e-18 && all(abs(g(1).sig0_ba - 0.196) < 1e-12));
assert(abs(g(1).acc_noise - 4e-3) < 1e-18 && abs(sqrt(g(1).ba_gm_q) - 6e-3) < 1e-15 && g(1).ba_gm_tau == 300);
assert(abs(g(2).bg_gm_sig0 - 0.002449*pi/180) < 1e-18 && g(2).bg_gm_tau == 100);
assert(g(3).q_bg == b.q_bg && g(3).bg_gm_q == 0);
assert(abs(s.plat(2).m - 1.55) < 1e-12 && abs(s.plat(3).D1(1, 1) - 0.192) < 1e-12);
assert(abs(s.iec_Lc - 113.4) < 1e-9 && s.iec_a == 12 && abs(s.iec_b - 0.12) < 1e-15);

%% With the WP1 IMU model and no aid, WP1BS_PCRB equals BND_PCRB
r0 = bnd_pcrb(lin, nom, bs, o);
assert(norm(r1.P_diag(:) - r0.P_diag(:)) < 1e-9*norm(r0.P_diag(:)));
assert(norm(r1.P_ph(:) - r0.P_ph(:)) < 1e-9*norm(r0.P_ph(:)));

%% Gauss-Markov biases add uncertainty; their absence is exact
gz = g(3);
gz.q_bg = 0;
rz = wp1bs_pcrb(lin, nom, bs, o, gz, []);
gm = gz;
gm.bg_gm_q = 1e-8;
gm.bg_gm_tau = 50;
rm = wp1bs_pcrb(lin, nom, bs, o, gm, []);
sz = bnd_summary(rz, nom, bs);
sm = bnd_summary(rm, nom, bs);
assert(all(sm.pos >= sz.pos*(1 - 1e-9)) && sm.metric(1) >= sz.metric(1)*(1 - 1e-9));
assert(sm.metric(1) > sz.metric(1)*(1 + 1e-6));

%% UWB ranging bounds the position along the anchor line and is unused beyond its range
k0 = r1.k_loss;
u.a = nom.x(1:3, k0) + [0; 100; p.wind.altitude];
u.sigma = s.uwb_sigma;
u.every = s.uwb_every;
u.rmax = s.uwb_rmax;
ru = wp1bs_pcrb(lin, nom, bs, o, g(3), u);
su = bnd_summary(ru, nom, bs);
s3 = bnd_summary(r1, nom, bs);
assert(ru.n_uwb > 0 && su.pos(end) < s3.pos(end));
P = ru.P_ph(:, :, end);
assert(sqrt(P(2, 2)) < 1);
uf = u;
uf.a = nom.x(1:3, k0) + [0; 1000; p.wind.altitude];
rf = wp1bs_pcrb(lin, nom, bs, o, g(3), uf);
assert(rf.n_uwb == 0 && isequal(rf.P_ph, r1.P_ph));

%% IEC coherence decorrelates more than Davenport (offset term); both are zero at the station
coh = struct('model', 'iec', 'a', s.iec_a, 'b', s.iec_b, 'Lc', s.iec_Lc);
assert(wp1b_uplink_range(s.w, 0, coh) == 0);
for r = [100 300 1000]
    [~, si] = wp1b_uplink_range(s.w, r, coh);
    [~, sd] = wp1b_uplink_range(s.w, r);
    assert(si > sd);
end

%% The drag-scale states scale the linear drag of the linear-drag platforms
m2 = wp1bs_model_params(p, bs, s.plat(2));
x = nom.x(:, end);
u2.T = m2.m*p.g;
u2.omega_m = zeros(3, 1);
[~, H] = bnd_lin(x, u2, m2, {'acc'}, b.jac_eps);
assert(norm(H(1:2, I.e.kd(1:2))) > 0 && norm(H(:, I.e.kd(3))) == 0);
[~, H1] = bnd_lin(x, u2, m1, {'acc'}, b.jac_eps);
assert(norm(H1(:, I.e.kd)) > 0);

%% T_safe: first crossing of the half-width, Inf if never, 0 if already above
ser.t = 0:1:10;
ser.rms = 2 + (0:10);
ser.max = ser.rms/2;
T = wp1b_tsafe(ser, [1 5 11.5 100], 'rms');
assert(T(1) == 0 && abs(T(2) - 3) < 1e-12 && abs(T(3) - 9.5) < 1e-12 && isinf(T(4)));
T95 = wp1b_tsafe(ser, 2.45*ser.max(4), '95');
assert(abs(T95 - 3) < 1e-12);
