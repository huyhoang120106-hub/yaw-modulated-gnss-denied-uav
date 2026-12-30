% TEST_WPN Script-based matlab.unittest tests for WP-N (learned wind-induced control).
% Run: addpath('checks'); add_project_paths; runtests('tests/test_wpn.m')
% (GNU Octave: run('tests/test_wpn.m') after add_project_paths.)
% Each section is one test and uses only the variables defined above the first section.

root = add_project_paths();
for d = {'wpr', 'wps', 'wpn'}
    addpath(fullfile(root, 'experiments', d{1}));
end
p = params_default();
w = wpr_params(p);
n = wpn_params(p);
em = wpr_model(p, w, [0.3; -0.5], [0.2; 0.1]);
cm = struct('kp', 0.64, 'kd', 1.44, 'tau_tilt', 0.1, 'k_yaw', 2, 'tilt_max', 0.6);
xh = zeros(23, 1);
xh(1:7) = [1; -2; 0.5; 0.3; 0.02; -0.01; 0.4];
xh(13:16) = [3; -1; 0.4; 0.2];
xh(22:23) = 1;
ref = [0; 0; 1; 0; 0.1; 0; 0.4; 0];

%% Parameter file: one class tag per value; network below the size limit
[bad, nv] = p3_param_classes(fullfile(root, 'experiments', 'wpn', 'wpn_params.m'));
assert(isempty(bad), strjoin(bad, '; '));
assert(nv > 40);
sz = [n.nn.n_feat*n.nn.window*n.nn.rate, n.nn.hidden, 2];
np = sum(sz(1:end - 1).*sz(2:end)) + sum(sz(2:end));
assert(np == 3314 && np < n.nn.max_params);

%% Controller: the 'ekf' feed-forward equals P2D_CONTROLLER; 'wind' with the estimate's wind too
w1 = p2d_controller(xh, ref, cm, em);
[w2, th2] = wpn_controller(xh, ref, cm, em, struct('mode', 'ekf'), zeros(2, 1));
w3 = wpn_controller(xh, ref, cm, em, struct('mode', 'wind', 'w', xh(13:14) + xh(15:16)), zeros(2, 1));
assert(norm(w1 - w2) < 1e-12 && norm(w2 - w3) < 1e-12 && norm(th2) <= cm.tilt_max + 1e-12);
R = rot2d(xh(7));
d = R*p2d_drag(R.'*(xh(3:4) - xh(13:14) - xh(15:16)), em.drag)/em.m;
w4 = wpn_controller(xh, ref, cm, em, struct('mode', 'dob', 'd', d), zeros(2, 1));
assert(norm(w4 - w1) < 1e-12);
[~, th5] = wpn_controller(xh, ref, cm, em, struct('mode', 'wind', 'w', zeros(2, 1)), [0.01; -0.02]);
[~, th6] = wpn_controller(xh, ref, cm, em, struct('mode', 'wind', 'w', zeros(2, 1)), zeros(2, 1));
assert(norm(th5 - th6 - [0.01; -0.02]) < 1e-12);

%% Dryden 2D: stationary, sigma^2 on both axes, spatial state independent of V, time form at constant V
D = wpn_dryden2(7, 1e-3, 1.5, 116);
P1 = D.Phi*D.P0*D.Phi.' + D.L*D.L.';
assert(norm(P1 - D.P0) < 1e-9*norm(D.P0));
assert(norm(diag(D.C*D.P0*D.C.') - 1.5^2*[1; 1]) < 1e-9);
D2 = wpn_dryden2(2, 1e-3, 1.5, 116);
assert(D2.Phi(1, 1) > D.Phi(1, 1) && isequal(D2.C, D.C) && norm(D2.P0 - D.P0) < 1e-12*norm(D.P0));
wd = struct('sigma_u', 1.5, 'sigma_v', 1.5, 'sigma_w', 1, 'L_u', 116, 'L_v', 116, 'L_w', 20);
Dt = dryden3_disc(7, 0.01, wd);
Ds = wpn_dryden2(7, 0.01, 1.5, 116);
Pt = zeros(5);
for k = 1:20000
    Pt = Dt.Phi*Pt*Dt.Phi.' + Dt.L*Dt.L.';
end
for lag = [10 100 300]
    ct = diag(Dt.C(1:2, :)*Dt.Phi^lag*Pt*Dt.C(1:2, :).');
    cs = diag(Ds.C*Ds.Phi^lag*Ds.P0*Ds.C.');
    assert(norm(ct - cs) < 1e-3*1.5^2);
end

%% Consider states: no measurement moves the wind; without the mask the step is unchanged
o = wps_ekf_consts(em, struct('qc', 0, 'mag3', false));
P = 0.01*eye(23);
x0 = xh;
[xa, Pa] = wps_ekf_step(x0, P, [0; 0; 0.01], [-1; 0.5], 0.4, [1.2; -1.9], em, o);
o.keep = ones(23, 1);
[xb, Pb] = wps_ekf_step(x0, P, [0; 0; 0.01], [-1; 0.5], 0.4, [1.2; -1.9], em, o);
assert(isequal(xa, xb) && isequal(Pa, Pb));
o.keep(13:16) = 0;
[xc, Pc] = wps_ekf_step(x0, P, [0; 0; 0.01], [-1; 0.5], 0.4, [1.2; -1.9], em, o);
assert(norm(xc(13:14) - x0(13:14)) < 1e-15 && norm(xc(15:16) - em.gust_a*x0(15:16)) < 1e-15);
assert(norm(xa(13:14) - x0(13:14)) > 0 && norm(xc(1:2) - xa(1:2)) < 1e-12 && all(eig((Pc + Pc.')/2) > 0));   % one step: other gains unchanged

%% Wind pseudo-measurement pulls the wind estimate to the measurement
[x1, P1w] = wpn_wind_update(xh, eye(23), [5; 5], 1e-6*eye(2));
assert(norm(x1(13:14) + x1(15:16) - [5; 5]) < 1e-3 && trace(P1w(13:16, 13:16)) < 4);

%% Training paths respect the speed, acceleration and airspeed limits
u = 0.37 + 0.6*mod((1:21).'*0.618, 1);
wbar = [6; -4];
P = wpn_train_path(u, n, wbar);
vm = 0;
am = 0;
air = 0;
for t = 0:0.5:n.T_train
    r = wpn_path_ref(t, P);
    vm = max(vm, norm(r(3:4)));
    am = max(am, norm(r(5:6)));
    air = max(air, norm(r(3:4) - wbar));
end
assert(vm <= n.path.v_max + 1e-9 && am <= n.path.a_max + 1e-9 && air <= n.path.air_max + 1e-6);
r0 = wpn_path_ref(5, P);
assert(norm(r0(1:6)) == 0 && r0(7) == P.psi0);

%% Network: training lowers the loss on a smooth toy map; bounded forward pass
nn = n.nn;
nn.hidden = [8 8];
nn.epochs = 60;
nn.batch = 64;
nn.patience = 60;
X = reshape(sin((1:4*600).'*0.37), 4, 600);
Y = [X(1, :).*X(2, :); tanh(X(3, :) - X(4, :))];
[net, hist] = wpn_nn_train(X, Y, X(:, 1:100), Y(:, 1:100), nn);
assert(hist.val(end) < 0.5*hist.val(1) && hist.n_params == 4*8 + 8 + 8*8 + 8 + 8*2 + 2);
Yh = wpn_nn_forward(net, X);
assert(isequal(size(Yh), [2 600]) && all(isfinite(Yh(:))));

%% Simulator: deterministic per seed; zero-wind flight has zero truth wind
nq = n;
nq.T_train = 4;
nq.loss_train = [2 3];
a = wpn_simulate(p, w, nq, 91001, 'train', struct());
b = wpn_simulate(p, w, nq, 91001, 'train', struct());
c = wpn_simulate(p, w, nq, 91001, 'train', struct('wind_off', true));
assert(isequal(a.log, b.log) && all(c.log.w_true(:) == 0) && any(a.log.w_true(:) ~= 0));
assert(size(a.log.feat, 1) == n.nn.n_feat && size(a.log.feat, 2) == nq.T_train*n.nn.rate);
assert(any(a.log.post) && ~all(a.log.post));

%% Real-wind test path: the measured series replaces mean + gust; feature selection of the network
nq = n;
nq.t_loss_range = [2 2];
nq.outage = 2;
nq.log_tau = 0:2;
fs = 20;
tw = (0:fs*800)/fs;
Wd.fs = fs;
Wd.w = {[3 + 0.5*sin(0.3*tw); -1 + 0.2*cos(0.7*tw)]};
Wd.valid = {true(size(tw))};
Wd.files = {'synthetic'};
net0 = struct('mu', zeros(10, 1), 'sd', ones(10, 1), 'ymu', zeros(2, 1), 'ysd', ones(2, 1), ...
    'W', {{zeros(2, 10)}}, 'b', {{zeros(2, 1)}});
o = struct('methods', {{'N0', 'N4b'}}, 'wind_data', Wd, 'nn', struct('net', net0, 'bound', 0.1, 'R', eye(2), 'idx', 1:1), ...
    'dob', struct('omega', 1, 'R', eye(2)));
r = wpn_simulate(p, w, nq, 92101, 'test', o);
s0 = r.params.wind_source.start;
assert(norm(r.res.N0.w_true(:, 1) - Wd.w{1}(:, s0 + round(r.t_loss*fs))) < 1e-9);   % truth wind = the series at t_loss
assert(all(isfinite(r.res.N0.x_true(:))) && all(r.res.N4b.dth == 0) && isnan(r.res.N4b.w_hat(1, end)));
assert(r.params.sigma_u == 0 && isfield(r.params, 'wind_source'));

%% Escape study: IMU grades and the step 0 options
for addp = {'wpt', 'wpc2', 'wpc3'}
    addpath(fullfile(root, 'experiments', addp{1}));
end
[pT, wT] = wpn_level(p, w, n, 'T');
assert(abs(pT.imu.gyro.noise_density - 0.15/60*pi/180) < 1e-15 && abs(wT.g1.bg_gm_sigma - 0.3/3600*pi/180) < 1e-15);
assert(isfield(wT, 'lvl') && ~wT.lvl.scale && abs(wT.lvl.ba_gm_sig0 - 0.04e-3*p.g) < 1e-15);
[p1, w1] = wpn_level(p, w, n, 'G1');
assert(isequaln(p1, p) && isequaln(w1, w));   % NaN fields in p
nq = n;
nq.t_loss_range = [12 12];
nq.outage = 2;
nq.log_tau = 0:2;
a = wpn_simulate(p, w, nq, 92101, 'test', struct('methods', {{'N2'}}, 'log_pre', true, 'cal_sweep', 2, 'e0_consider', [22 23]));
b = wpn_simulate(p, w, nq, 92101, 'test', struct('methods', {{'N2'}}, 'log_pre', true));
assert(all(a.pre.x(22:23, end) == 1) && any(b.pre.x(22:23, end) ~= 1));   % consider: k_d never updated
assert(abs(wrap_pi(a.pre.xt(7, end) - p.proto2d.psi0)) > 0.5 && abs(wrap_pi(b.pre.xt(7, end) - p.proto2d.psi0)) < 0.1);   % sweeping at t = 12 s
assert(isequal(size(a.res.N2.Ppp), [2 2 3]) && all(all(abs(a.res.N2.Ppp(:, :, 1) - diag(a.res.N2.P_diag(:, 1))) < 1e-9 + abs(a.res.N2.Ppp(1, 2, 1)))));

%% Motor vibration option: opt.vib = 0 leaves the run unchanged; on, it changes the IMU samples only
nq = n;
nq.t_loss_range = [12 12];
nq.outage = 2;
nq.log_tau = 0:2;
o = struct('methods', {{'N2'}}, 'log_pre', true);
a = wpn_simulate(p, w, nq, 92101, 'test', o);
o.vib = 0;
b = wpn_simulate(p, w, nq, 92101, 'test', o);
o.vib = 3;
c = wpn_simulate(p, w, nq, 92101, 'test', o);
assert(isequaln(a.res, b.res) && isequaln(a.pre, b.pre) && ~isequal(a.pre.x, c.pre.x));
assert(n.vib.acc_rms_range(1) == 0 && n.vib.gyro_gsens_range(1) == 0 && n.vib.exp_omega == 2);

%% Consolidated platform (SK8 + Pixhawk 4): class tags; only GNSS, magnetometer and G1 gyro bias change; grades swap the IMU only
[bad, nv] = platform_param_classes();
assert(isempty(bad) && nv > 40, strjoin(bad, '; '));
c = sk8_px4_params(p);
[pc, wc] = wpn_sk8px4(p, w, c);
assert(abs(c.gnss.sigma_tot - 2.5/sqrt(2*log(2))) < 1e-12 && abs(c.mag.heading_quant - 0.3/sqrt(12)/(50*cos(p.mag.inclination))) < 1e-15);
assert(abs(c.mag.heading_noise - pi/180) < 1e-15 && abs(c.mag.heading_set(3) - 3*pi/180) < 1e-15 && pc.mag.heading_noise == c.mag.heading_noise);
[pl, wl] = wpn_sk8px4(p, w, c, 'LOWER');
assert(isequaln(pl, pc) && wl.g1.gyro_thermal == 0 && wl.g1.bg_gm_sigma == 0 && wl.est.q_bg == wc.est.q_bg);   % E0 the same for both drift levels
assert(isequaln(rmfield(pc, {'gnss', 'mag'}), rmfield(p, {'gnss', 'mag'})) && pc.gnss.sigma_h < c.gnss.sigma_tot);
assert(wc.g1.gyro_thermal == 0 && wc.g1.bg_gm_zero_start && wc.g1.bg_gm_sigma == c.imu.drift_sig_inf && isequaln(rmfield(wc, {'g1', 'est'}), rmfield(w, {'g1', 'est'})));
assert(abs(wc.est.q_bg/p.proto2d.est.q_bg - 1) < 2e-3);   % amendment 3: E0 random walk 0.11% above the amendment-2 value
[pI, wI] = wpn_level(pc, wc, n, 'I');
assert(isequaln(pI.gnss, pc.gnss) && isequaln(pI.mag, pc.mag) && isequaln(pI.uav, pc.uav) && isequaln(pI.drag, pc.drag) && isequaln(pI.wind, pc.wind));
nq = n;
nq.t_loss_range = [12 12];
nq.outage = 2;
nq.log_tau = 0:2;
a = wpn_simulate(pc, wc, nq, 92101, 'test', struct('methods', {{'N2'}}, 'bias_only', true));
b = wpn_simulate(pl, wl, nq, 92101, 'test', struct('methods', {{'N2'}}, 'bias_only', true));
assert(all(a.bg_drift(:, 1) == 0) && all(a.bg_drift(:, end) ~= 0) && isempty(b.bg_drift));   % drift from take-off; none in LOWER
r = wpn_simulate(pc, wc, nq, 92101, 'test', struct('methods', {{'N2'}}));
assert(all(isfinite(r.res.N2.x_hat(:))) && all(r.params.imu.cg == 0));

%% NEES / NIS log (stage 1): does not change the flight; NIS of each GNSS update logged
nq = n;
nq.t_loss_range = [12 12];
nq.outage = 2;
nq.log_tau = 0:2;
c = sk8_px4_params(p);
[pc, wc] = wpn_sk8px4(p, w, c);
o = struct('methods', {{'N2'}}, 'log_pre', true);
a = wpn_simulate(pc, wc, nq, 92101, 'test', o);
o.log_nees = true;
b = wpn_simulate(pc, wc, nq, 92101, 'test', o);
assert(isequaln(a.res, b.res) && isequaln(a.pre, b.pre) && ~isfield(a, 'nees'));
assert(all(isfinite(b.nees.x(:))) && all(b.nees.nis > 0) && numel(b.nees.nis) == 12*5 - 1 && all(isfinite(b.nees.bg_true(:))));
assert(abs(wc.est.q_bg^2*p.sim.dt_filter/(c.imu.drift_sig_inf^2*(1 - exp(-2*p.sim.dt_filter/c.imu.drift_tau))) - 1) < 1e-12);   % matched Q

%% Stage 1b E0 (33 states): zero added uncertainty reproduces E0; consider states never move
nq = n;
nq.t_loss_range = [12 12];
nq.outage = 2;
nq.log_tau = 0:2;
c = sk8_px4_params(p);
[pc, wc] = wpn_sk8px4(p, w, c);
o = struct('methods', {{'N2'}}, 'log_nees', true, 'e0_consider', [22 23]);
a = wpn_simulate(pc, wc, nq, 92101, 'test', o);
z = c.e0x;
z.ea_sigma = [0; 0];
z.sa_sigma = zeros(4, 1);
z.sg_sigma = zeros(4, 1);
o.e0_aug = z;
b = wpn_simulate(pc, wc, nq, 92101, 'test', o);
d = b.nees.x(1:23, :) - a.nees.x;
assert(max(abs(d(:))) < 1e-9 && max(max(max(abs(b.nees.P(1:23, 1:23, :) - a.nees.P)))) < 1e-12);
o.e0_aug = c.e0x;
f = wpn_simulate(pc, wc, nq, 92101, 'test', o);
assert(size(f.nees.x, 1) == 33 && all(all(f.nees.x(26:33, :) == 0)) && any(f.nees.x(24, :) ~= 0) && all(isfinite(f.nees.P(:))));
assert(all(abs(squeeze(f.nees.P(26, 26, :)) - c.e0x.sa_sigma(1)^2) < 1e-15));   % consider: prior kept

%% E0-std (stage 1c): C1 = stage 1 E0 + F2 consider states, F1 inert
c = sk8_px4_params(p);
o = wpn_e0_std(struct('methods', {{'N2'}}), c, n);
assert(isequal(o.e0_aug.ea_sigma, [0; 0]) && isequal(o.e0_aug.sa_sigma, c.e0x.sa_sigma) && isequal(o.e0_aug.sg_sigma, c.e0x.sg_sigma));
assert(o.cal_sweep == n.esc.cal_sweep && isequal(o.e0_consider, n.esc.e0_consider));

%% t_loss snapshot (stage 2): flight unchanged, state and truth at t_loss
nq = n;
nq.t_loss_range = [12 12];
nq.outage = 2;
nq.log_tau = 0:2;
o = struct('methods', {{'N2'}}, 'log_pre', true);
a = wpn_simulate(p, w, nq, 92101, 'test', o);
o.log_loss = true;
b = wpn_simulate(p, w, nq, 92101, 'test', o);
assert(isequaln(a.res, b.res) && isequaln(a.pre, b.pre) && abs(b.at_loss.t - b.t_loss) < 1e-12 && numel(b.at_loss.x) == 23);
assert(norm(b.at_loss.xt(1:2) - b.res.N2.x_true(:, 1)) < 1e-12 && all(isfinite(b.at_loss.ba_true)));

%% Truth ablation at t_loss (stage 3): baseline branch unchanged; reset states equal the truth
nq = n;
nq.t_loss_range = [12 12];
nq.outage = 2;
nq.log_tau = 0:2;
o = struct('methods', {{'N2'}}, 'log_pre', true);
a = wpn_simulate(p, w, nq, 92101, 'test', o);
o.loss_ablate = {'wind', 'tilt_ba', 'vel'};
b = wpn_simulate(p, w, nq, 92101, 'test', o);
assert(isequaln(a.res, b.res) && isequaln(a.pre, b.pre) && all(isfield(b.res_abl, {'wind', 'tilt_ba', 'vel'})));
assert(norm(b.res_abl.vel.x_hat(:, 1) - b.res.N2.x_hat(:, 1)) < 1.0 && ~isequal(b.res_abl.vel.x_hat, b.res.N2.x_hat));

%% Shadow FEJ filter (stage 5): E0-std flight unchanged; FEJ estimate logged
nq = n;
nq.t_loss_range = [12 12];
nq.outage = 2;
nq.log_tau = 0:2;
c = sk8_px4_params(p);
[pc, wc] = wpn_sk8px4(p, w, c);
o = wpn_e0_std(struct('methods', {{'N2'}}), c, n);
a = wpn_simulate(pc, wc, nq, 92101, 'test', o);
o.shadow_fej = true;
b = wpn_simulate(pc, wc, nq, 92101, 'test', o);
f = {'x_true', 'x_hat', 'P_diag', 'Ppp', 'p_ref', 'w_true', 'w_hat'};
for i = 1:numel(f)
    assert(isequaln(a.res.N2.(f{i}), b.res.N2.(f{i})));
end
assert(all(isfinite(b.res.N2.x_hat_s(:))) && all(isfinite(b.res.N2.Ppp_s(:))) && ~isequal(b.res.N2.x_hat_s, b.res.N2.x_hat));

%% Pre-entry sweep (stage 5b): sweeps only inside [t_loss - T_cal, t_loss], heading then held; 'all' oracle
nq = n;
nq.t_loss_range = [30 30];
nq.outage = 3;
nq.log_tau = 0:3;
o = struct('methods', {{'N2'}}, 'log_pre', true);
a = wpn_simulate(p, w, nq, 92101, 'test', o);
o.pre_sweep = 10;
o.loss_ablate = {'all'};
b = wpn_simulate(p, w, nq, 92101, 'test', o);
psi_end = yaw_policy('alternating', 10, p.proto2d.psi0, p.yaw.amp, p.yaw.rate);
assert(isequaln(a.pre.xt(:, 1:20), b.pre.xt(:, 1:20)) && abs(b.pre.xt(7, 26) - p.proto2d.psi0) > 0.5);
assert(abs(wrap_pi(b.pre.xt(7, end) - psi_end)) < 0.3 && isfield(b.res_abl, 'all') && all(isfinite(b.res_abl.all.x_hat(:))));

%% Mission mode (stage P2): GNSS denied beyond the edge, regained on the return; branches flown
nq = n;
nq.t_loss_range = [60 60];
c = sk8_px4_params(p);
[pc, wc] = wpn_sk8px4(p, w, c);
o = wpn_e0_std(struct('methods', {{'N2'}}), c, n);
o.mission = struct('v', 5, 'tilt_max', 1, 'W', 50, 'T_cal', 3, 'horizon', 20, 'T_extra', 150, 'va_max', 14.7, ...
    'tol', 10, 'grid', 10, 'return_mode', 'none', 'oracles', true, 'reenter_max', 30);
r = wpn_simulate(pc, wc, nq, 92101, 'test', o);
m = r.mis;
assert(~r.infeasible && m.ret.regained && m.S1.entered && m.S2.entered && m.O3.entered);
assert(isfinite(m.S0.Lc) && m.S0.Lc > 0 && isfinite(m.S1.Lc) && isfinite(m.O3.Lc) && abs(m.s_e_hat - m.s_e) < 5);
assert(m.S1.Lc ~= m.S2.Lc || m.S1.err.tilt ~= m.S2.err.tilt);   % the sweep changes the S2 branch

%% Shadow linear filter (stage A1d): E0's S0 results unchanged; the shadow gives a finite L_lin
% (one section with the A1e, B1, B1-diag and B1g checks below: they reuse its flights, and
% matlab.unittest gives each section only the variables defined above the first section)
nq = n;
nq.t_loss_range = [70 70];
c = sk8_px4_params(p);
[pc, wc] = wpn_sk8px4(p, w, c);
o = wpn_e0_std(struct('methods', {{'N2'}}), c, n);
o.mission = struct('v', 5, 'tilt_max', 1, 'W', [20 50], 'T_cal', 3, 'horizon', 40, 'T_extra', 150, 'va_max', 14.7, ...
    'tol', 10, 'grid', 10, 'return_mode', 'none', 'oracles', false, 'reenter_max', 30, 'shadow_only', true);
a = wpn_simulate(pc, wc, nq, 92101, 'test', o);
Ps = a1b_params(pc, c, n, 5, [0; 0], pc.wind.sigma_u);
Ps.dt = 4*pc.sim.dt_filter;
Ps.scale_on = 1;
o.mission.shadow = struct('base', Ps, 'consider', [18 19 22:25], 't_s', 60);
b = wpn_simulate(pc, wc, nq, 92101, 'test', o);
for iW = 1:2
    assert(isequaln(a.mis.S0(iW).Lc, b.mis.S0(iW).Lc) && isequaln(a.mis.S0(iW).T_true, b.mis.S0(iW).T_true));
    assert(isfinite(b.mis.S0(iW).L_lin) && b.mis.S0(iW).L_lin > 0);
end

% --- Linear filter in the loop (stage A1e): flag off = the shadow run; on: the flight differs, L_lin finite
o.mission.shadow.control = false;
b0 = wpn_simulate(pc, wc, nq, 92101, 'test', o);
o.mission.shadow.control = true;
b1 = wpn_simulate(pc, wc, nq, 92101, 'test', o);
for iW = 1:2
    assert(isequaln(b0.mis.S0(iW).Lc, b.mis.S0(iW).Lc) && isequaln(b0.mis.S0(iW).L_lin, b.mis.S0(iW).L_lin));
    assert(isfinite(b1.mis.S0(iW).L_lin) && b1.mis.S0(iW).L_lin > 0);
end
assert(~isequaln([b1.mis.S0.Lc], [b.mis.S0.Lc]) || ~isequaln([b1.mis.S0.L_lin], [b.mis.S0.L_lin]));

% --- Linear filter with E0's drag model (stage B1): flag off = the A1e run; on: finite, different
o.mission.shadow.e0_drag = false;
b2 = wpn_simulate(pc, wc, nq, 92101, 'test', o);
assert(isequaln([b2.mis.S0.L_lin], [b1.mis.S0.L_lin]) && isequaln([b2.mis.S0.Lc], [b1.mis.S0.Lc]));
o.mission.shadow.e0_drag = true;
b3 = wpn_simulate(pc, wc, nq, 92101, 'test', o);
assert(all(isfinite([b3.mis.S0.L_lin])) && ~isequaln([b3.mis.S0.L_lin, b3.mis.S0.Lc], [b1.mis.S0.L_lin, b1.mis.S0.Lc]));

% --- Operating-point refresh, nonlinear drag, linear law (stage B1-diag): empty relin = the B1 run
o.mission.shadow.relin = '';
b4 = wpn_simulate(pc, wc, nq, 92101, 'test', o);
assert(isequaln([b4.mis.S0.L_lin, b4.mis.S0.Lc], [b3.mis.S0.L_lin, b3.mis.S0.Lc]));
o.mission.shadow.T_rl = 1;
for v = {'loss', 'nl'}
    o.mission.shadow.relin = v{1};
    b5 = wpn_simulate(pc, wc, nq, 92101, 'test', o);
    assert(all(isfinite([b5.mis.S0.L_lin])) && all([b5.mis.S0.L_lin] > 0));
end
assert(~isequaln([b5.mis.S0.L_lin, b5.mis.S0.Lc], [b3.mis.S0.L_lin, b3.mis.S0.Lc]));
o.mission.shadow.relin = '';
o.mission.shadow.base.D1 = pc.drag.linear_fit.D1(1:2, 1:2);
b6 = wpn_simulate(pc, wc, nq, 92101, 'test', o);
assert(all(isfinite([b6.mis.S0.L_lin])) && ~isequaln([b6.mis.S0.L_lin], [b3.mis.S0.L_lin]));
Pl = Ps;
Pl.D1 = 2*eye(2);
Ml = a1b_model(Pl, false);
assert(norm(Ml.Ha(:, 3:4) + Pl.D1/Pl.m) < 1e-12);

% --- Mixed drag law (stage B1g): model Jacobians; Lg finite; mixed truth changes the flight
Pm = Ps;
Pm.mixed = true;
Pm.D1 = diag([1.5 1]);
Pm.D2 = diag([0.1 0.07]);
Pm.sD1 = [0.3; 0.2];
Pm.sD2 = [0.05; 0.04];
Pm.v0 = [5; 0];
Pm.wbar = [-3; 1];
Mm = a1b_model(Pm, false);
va = Pm.v0 - Pm.wbar;
assert(Mm.n == 27 && isequal(Mm.iD2, 26:27));
assert(norm(Mm.Ha(:, 18:19) + diag(va)/Pm.m) < 1e-12 && norm(Mm.Ha(:, 26:27) + norm(va)*diag(va)/Pm.m) < 1e-12);
h = 1e-6;
Jn = zeros(2);
f0 = -(Pm.D1*va + norm(va)*Pm.D2*va);
for j = 1:2
    d = va;
    d(j) = d(j) + h;
    Jn(:, j) = (-(Pm.D1*d + norm(d)*Pm.D2*d) - f0)/h;
end
assert(norm(Mm.Ha(:, 3:4)*Pm.m - Jn) < 1e-5);
X0 = a1c_prior(Pm);
assert(size(X0, 1) == 27 && abs(X0(18, 18) - 0.09) < 1e-15 && abs(X0(27, 27) - 0.04^2) < 1e-15);
o.mission.shadow = rmfield(o.mission.shadow, 'relin');
o.mission.shadow.base = Ps;
o.mission.shadow.mixed = struct('share', [0.8; 0.75], 'V_ref', 10, 'rD1', 0.25, 'rD2', 0.55);
o.mission.shadow.consider = 22:25;
b7 = wpn_simulate(pc, wc, nq, 92101, 'test', o);
assert(all(isfinite([b7.mis.S0.L_lin])) && all([b7.mis.S0.L_lin] > 0));
o.truth_drag = struct('share', [0.8; 0.75], 'V_ref', 10);
b8 = wpn_simulate(pc, wc, nq, 92101, 'test', o);
assert(all(isfinite([b8.mis.S0.L_lin])) && ~isequaln([b8.mis.S0.Lc], [b7.mis.S0.Lc]));
