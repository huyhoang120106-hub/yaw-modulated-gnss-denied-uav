function out = wpn_simulate(p, w, n, seed, mode, opt)
%WPN_SIMULATE One WP-N flight (analysis/decision_criterion_wpn.md).
%   out = WPN_SIMULATE(p, w, n, seed, mode, opt), p = params_default(), w = WPR_PARAMS(p)
%   (IMU level G1), n = WPN_PARAMS(p).
%   mode 'train': a training / validation flight of n.T_train s on a WPN_TRAIN_PATH
%     path, GNSS lost at U(n.loss_train), the shared stack (E0, P2D controller with E0's
%     wind feed-forward) throughout. opt.wind_off = true flies it with zero wind (same
%     draws). out.log (5 Hz, sample j at t = j/n.nn.rate): feat (11), th_cmd (2, N-E,
%     mean over the interval), psi_hat, v_hat (2), kd_hat (2), w_true (2, N-E), dob
%     (2 x numel(n.dob_omega), N-E drag acceleration), a_own (2, N-E: R f_d(R' v_hat)/m),
%     post (after t_loss).
%   mode 'test': the WP-S path with the heading held, t_loss ~ U(n.t_loss_range); the
%     shared stack to t_det, then one branch per method in opt.methods (N0 ... N4).
%     opt.nn (net, bound, R) for N4, opt.dob (omega, R) for N1. Exploratory ablations
%     (not in the criterion): N1c, N4c = the control of N1, N4 without the wind
%     pseudo-measurement (navigation filter E0 unchanged). out.res.(method): t,
%     x_true, x_hat, P_diag, p_ref, w_true, w_hat (1 Hz from t_loss), events, diverged
%     (time at which the branch diverged: non-finite state or ground speed > 50 m/s; it
%     stops there, later log entries stay NaN; NaN = not diverged), n_skip (non-finite
%     wind estimates not fused).
%   opt.drag_u: estimator D2 = truth x (1 + 0.15 u); NaN (default) draws u per seed.
%   opt.wind_data (test mode, WP-N diagnostic): measured wind (WPN_WIND_DATA) instead of
%     mean + Dryden. The seed's u_wind(3) (unused by the Dryden test) picks a segment
%     start among all starts whose flight fits in one file; the truth wind is the
%     series linearly interpolated at the 1 ms sub-steps. The estimator keeps the
%     nominal gust model of the Dryden test. opt.nn.idx: rows of the 11 logged features
%     the network uses (default all). N4b (= N4c): N4's control without the wind
%     pseudo-measurement. opt.log_pre: log the estimate, truth, true wind and commanded
%     tilt at 1 Hz up to t_det (out.pre). The test log also has Ppp (2 x 2 x 121), the
%     position covariance. IMU levels other than G1: w.lvl (WPN_LEVEL), drawn after the
%     G1 draws so a G1 seed is unchanged. opt.e0_consider: E0 state indices held as
%     consider states in every method (no measurement updates them). opt.adapt_R = tau
%     [s]: E0's accelerometer noise plus the accelerometer's own variance over an
%     exponential window tau (sensor data only). opt.cal_sweep = n: n alternating heading
%     sweep cycles (+/-p.yaw.amp at p.yaw.rate) from q.traj.t_start, before any loss
%     (take-off calibration; independent of t_loss). opt.vib = k (default 0 = off):
%     motor-vibration noise, entry k of the n.vib ranges. White, unknown to E0, added to
%     the accelerometer (per-sample std a_k) and the gyroscope (g-sensitivity x a_k),
%     both scaled by (Omega/Omega_h)^n.vib.exp_omega = (T/T_h)^(exp_omega/2), T/T_h =
%     |f_z|/g (thrust over hover thrust). It reuses the white-noise samples (combined
%     std), so the draws, and every run with opt.vib = 0, are unchanged.
%   w.g1.bg_gm_zero_start = true (criterion v2 amendment 3): the G1 Gauss-Markov gyro bias
%     starts at 0 at take-off (t = 0) and is driven by the flight's own draws (C.Ngm), so it
%     does not depend on t_loss; absent or false: as before (stationary start, bit-identical).
%     opt.bias_only = true returns that series without flying (out.bg_drift, 3 x steps).
%   opt.log_nees (test mode, stage 1): 1 Hz log up to t_det of the E0 state and covariance and
%     the matching truth (p, v, tilt, heading, total gyro bias), and the NIS of every GNSS
%     update (out.nees). It does not change the flight.
%   opt.log_loss (test mode, stage 2): snapshot at t_loss (after the E0 step of k_loss), out.at_loss:
%     x, P, truth xt, gyro bias (turn-on + thermal + drift), accelerometer bias (turn-on +
%     thermal, and the effective one with the f_z cross-axis term, ba_true), true wind
%     (instantaneous; w_true10 = mean of the measured series over the last 10 s). Flight unchanged.
%   opt.shadow_fej = true (stage 5, with opt.e0_aug): a shadow FEJ copy of E0 (WPS_EKF_STEP_FEJ)
%     runs on the same sensor data (E0-std stays in the loop) and is logged after t_loss
%     (res.<method>.x_hat_s, Ppp_s). Without it the flight and its outputs are unchanged.
%   opt.pre_sweep = T_cal [s] (test mode, stage 5b, scenario: the entry time t_loss is known):
%     alternating +/-p.yaw.amp sweeps at p.yaw.rate in [t_loss - T_cal, t_loss] with GNSS on;
%     from t_loss on the heading is held at the value reached at t_loss (no return yaw).
%   opt.loss_ablate (test mode, method N2, stage 3): cell of 'wind', 'tilt_ba', 'vel'. The
%     shared stack is split at k_loss (the same flight); for each entry an extra N2 branch
%     starts at t_loss with E0's estimate of those states set to the truth, P unchanged
%     (out.res_abl.<name>, as out.res.N2). 'wind': mean-wind state = the true low-pass wind
%     (Dryden: the true mean; measured: its last 10 s mean), gust state = the rest of the
%     instantaneous true wind; 'tilt_ba': tilt and the effective accelerometer bias (turn-on
%     + thermal + f_z cross-axis term); 'vel': velocity. out.res.N2 is unchanged.
%   Truth diagnostics (stage 1a; absent = off, flight unchanged): opt.truth_no_scale = true
%     removes the accelerometer and gyro scale-factor and cross-axis errors from the truth
%     (drawn as before, then zeroed); opt.truth_wind_movmean = T [s] replaces the measured
%     wind segment by its centred T-second moving mean (same segment, same draws).
%   opt.e0_aug = a (stage 1b; method N2 only): E0 with 33 states (WPS_EKF_STEP_AUG; a =
%     SK8_PX4_PARAMS c.e0x): coloured accelerometer-model error (estimated) and accelerometer /
%     gyro x-y scale and cross-axis consider states. opt.cal_sweep_rate [rad/s] (stage 1b D6):
%     rate of the take-off sweeps instead of p.yaw.rate.
%   Draws (RAND_STREAM(seed)), the same in both modes: IMU errors, drag and gust
%   mismatch, initial noise, wind (speed, direction, sigma_u, altitude), t_loss, path,
%   then the noise sequences and the initial Dryden state. The estimators never read
%   the truth (CLAUDE.md rule 5).
if nargin < 6
    opt = struct();
end
if ~isfield(opt, 'drag_u')
    opt.drag_u = NaN;
end
train = strcmp(mode, 'train');
wind_off = isfield(opt, 'wind_off') && opt.wind_off;
q = p.proto2d;
dt = p.sim.dt_filter;
nsub = q.n_sub;
if train
    T_draw = n.T_train;
else
    T_draw = n.t_loss_range(2) + n.outage;
end
nkd = round(T_draw/dt);

% --- draws ------------------------------------------------------------------------------
rs = rand_stream(seed);
u_imu = 2*stream_rand(rs, 30, 1) - 1;
u_drag = 2*stream_rand(rs, 2, 1) - 1;
u_gust = 2*stream_rand(rs, 2, 1) - 1;
z_init = stream_randn(rs, 9, 1);
u_wind = stream_rand(rs, 4, 1);
u_loss = stream_rand(rs, 1, 1);
u_path = stream_rand(rs, 3 + 6*n.path.n_sin, 1);
C.Ngyro = stream_randn(rs, 3, nkd);
C.Nacc = stream_randn(rs, 2, nkd);
C.Nmag = stream_randn(rs, 1, nkd);
C.Nbeta = stream_randn(rs, 2, nkd);
C.Ngnss = stream_randn(rs, 2, nkd);
z_gm = stream_randn(rs, 3, 1);
C.Ngm = stream_randn(rs, 3, nkd);
C.Ndry = stream_randn(rs, 3, nkd*nsub);
z_dry = stream_randn(rs, 3, 1);
has_lvl = isfield(w, 'lvl');
if has_lvl
    % IMU level other than G1 (WPN_LEVEL; as WPS_SIMULATE), drawn after the G1 draws
    z_am = stream_randn(rs, 2, 1);
    C.Nam = stream_randn(rs, 2, nkd);
end
if isfinite(opt.drag_u)
    u_drag = opt.drag_u*[1; 1];
end
ie = imu_draw_errors(p.imu, u_imu);
ie.cg = w.g1.gyro_thermal*ie.cg;
if isfield(opt, 'truth_no_scale') && opt.truth_no_scale
    ie.Sa = zeros(3);
    ie.Sg = zeros(3);
end
C.has_lvl = has_lvl;
C.a_am = 0;
C.s_am = 0;
bam = zeros(2, 1);
if has_lvl
    Lv = w.lvl;
    if Lv.turn_on_gauss
        zu = sqrt(2)*erfinv(u_imu(:));
        ie.ba0 = Lv.sig0_ba(:).*zu(1:3);
        ie.bg0 = Lv.sig0_bg*zu(16:18);
    end
    if ~Lv.scale
        ie.Sa = zeros(3);
        ie.Sg = zeros(3);
    end
    ie.ca = Lv.acc_thermal*ie.ca;
    [C.a_am, C.s_am] = gauss_markov_coeffs(p.sim.dt_filter, Lv.ba_gm_tau, sqrt(Lv.ba_gm_q*Lv.ba_gm_tau/2));
    bam = Lv.ba_gm_sig0*z_am;
end

% --- wind, path, loss ----------------------------------------------------------------------
if train
    spd = n.train_speed(1) + diff(n.train_speed)*u_wind(1);
    sig = n.train_sigma(1) + diff(n.train_sigma)*u_wind(3);
    alt = n.train_alt(1) + diff(n.train_alt)*u_wind(4);
    t_loss = n.loss_train(1) + diff(n.loss_train)*u_loss;
    chi = 2*pi*u_wind(2);
    C.path = wpn_train_path(u_path, n, spd*[cos(chi); sin(chi)]);
    C.psi0 = C.path.psi0;
else
    spd = n.test_speed;
    sig = n.test_sigma;
    alt = n.test_alt;
    t_loss = n.t_loss_range(1) + diff(n.t_loss_range)*u_loss;
    C.psi0 = q.psi0;
    chi = n.test_dir;
end
C.Lw = mil_low_altitude(alt, p.wind.mil);   % MIL-F-8785C, h in ft (erratum 2026-10-29: was evaluated in m)
C.sig = sig;
C.wbar = spd*[cos(chi); sin(chi)];
C.Rw = [cos(chi), -sin(chi); sin(chi), cos(chi)];
if wind_off
    C.wbar = zeros(2, 1);
    C.sig = 0;
end
C.wd = [];
if ~train && isfield(opt, 'wind_data')
    W = opt.wind_data;
    nseg = round(T_draw*W.fs) + 2;
    ns_day = cellfun(@(x) size(x, 2), W.w) - nseg + 1;
    k0 = floor(u_wind(3)*sum(ns_day));
    iday = find(k0 < cumsum(ns_day), 1);
    s0 = k0 - sum(ns_day(1:iday - 1)) + 1;
    C.wd = W.w{iday}(:, s0:s0 + nseg - 1);
    if isfield(opt, 'truth_wind_movmean') && opt.truth_wind_movmean > 0
        C.wd = movmean(C.wd, round(opt.truth_wind_movmean*W.fs), 2);
    end
    C.wfs = W.fs;
    C.wbar = zeros(2, 1);
    C.sig = 0;
    C.wsrc = struct('file', W.files{iday}, 'start', s0, 'fs', W.fs);
end
C.V_min = n.V_min;
C.V_band = n.V_band;
% estimator gust model from the flight's nominal wind (criterion), same with wind_off
p.proto2d.gust.sigma = sig;
p.proto2d.gust.tau = C.Lw/max(spd, n.V_min);
p.wind.sigma_u = sig;
k_loss = round(t_loss/dt);
t_loss = k_loss*dt;
if train
    nk = nkd;
else
    nk = k_loss + round(n.outage/dt);
end
em = wpr_model(p, w, u_drag, u_gust);
ge = em.gnss_every;
k_det = ceil(k_loss/ge)*ge;
tm = p2d_truth_model(p);

% --- context ----------------------------------------------------------------------------------
C.train = train;
C.tm = tm;
C.em = em;
C.ie = ie;
C.dt = dt;
C.nsub = nsub;
C.k_loss = k_loss;
C.k_det = k_det;
C.t_loss = t_loss;
C.nk = nk;
C.cm = struct('kp', q.ctrl.wn^2, 'kd', 2*q.ctrl.zeta*q.ctrl.wn, 'tau_tilt', q.ctrl.tau_tilt, ...
    'k_yaw', q.ctrl.k_yaw, 'tilt_max', q.ctrl.tilt_max);
C.s_gyro = p.imu.gyro.noise_density/sqrt(dt);
C.s_acc = p.imu.acc.noise_density/sqrt(dt);
C.vib = isfield(opt, 'vib') && opt.vib > 0;
if C.vib
    C.vib_acc = n.vib.acc_rms_range(opt.vib);
    C.vib_gyro = n.vib.gyro_gsens_range(opt.vib)*C.vib_acc;
    C.vib_exp = n.vib.exp_omega/2;
end
C.s_mag = p.mag.heading_noise;
C.s_gnss = p.gnss.sigma_white;
[C.a_beta, C.s_beta] = gauss_markov_coeffs(dt, p.gnss.gm_tau, p.gnss.sigma_h);
[C.a_gm, C.s_gm] = gauss_markov_coeffs(dt, w.g1.bg_gm_tau, w.g1.bg_gm_sigma);
C.bser = [];
if isfield(w.g1, 'bg_gm_zero_start') && w.g1.bg_gm_zero_start
    % G1 gyro drift from take-off (amendment 3): b(0) = 0, then the Gauss-Markov recursion
    C.bser = zeros(3, nkd);
    for k = 2:nkd
        C.bser(:, k) = C.a_gm*C.bser(:, k - 1) + C.s_gm*C.Ngm(:, k - 1);
    end
end
if isfield(opt, 'bias_only') && opt.bias_only
    out = struct('seed', seed, 't_loss', t_loss, 'dt', dt, 'bg_drift', C.bser);
    return;
end
C.dT_end = p.imu.temp.dT;
C.duration = p.outage.duration;
Bn = p.mag.B_ned(:);
C.d_psi = -atan2(Bn(2), Bn(1));
C.o = wps_ekf_consts(em, struct('qc', 0, 'mag3', false));
if isfield(opt, 'e0_consider') && ~isempty(opt.e0_consider)
    % E0 consider states (escape criterion step 0): never updated, covariance kept
    C.o.keep = ones(23, 1);
    C.o.keep(opt.e0_consider) = 0;
end
C.o_consider = C.o;
C.o_consider.keep = ones(23, 1);
if isfield(C.o, 'keep')
    C.o_consider.keep = C.o.keep;
end
C.o_consider.keep(13:16) = 0;
C.aug = isfield(opt, 'e0_aug') && ~isempty(opt.e0_aug);
if C.aug
    assert(~train && isequal(opt.methods, {'N2'}), 'wpn_simulate:aug', 'opt.e0_aug: test mode, method N2 only');
    C.o = wps_ekf_consts_aug(em, struct('qc', 0, 'mag3', false), opt.e0_aug);
    C.o.keep = ones(C.o.n, 1);
    C.o.keep([C.o.ix_sa, C.o.ix_sg]) = 0;
    if isfield(opt, 'e0_consider') && ~isempty(opt.e0_consider)
        C.o.keep(opt.e0_consider) = 0;
    end
end
C.n_s = round(1/(n.nn.rate*dt));
C.n_win = round(n.nn.window*n.nn.rate);
C.n_pseudo = round(n.pseudo_dt/dt);
C.n_log = round(1/dt);
C.ntau = numel(n.log_tau);
C.v_div = 50;                       % ground speed [m/s] taken as divergence (criterion amendment 2)
C.log_pre = false;
C.log_nees = isfield(opt, 'log_nees') && opt.log_nees;
C.log_loss = isfield(opt, 'log_loss') && opt.log_loss;
C.adapt_R = isfield(opt, 'adapt_R') && opt.adapt_R > 0;
if C.adapt_R
    C.a_R = exp(-dt/opt.adapt_R);   % opt.adapt_R: time constant [s] of the variance estimate
end
if train
    C.omega = n.dob_omega;
else
    C.omega = [];
    if isfield(opt, 'dob')
        C.omega = opt.dob.omega;
    end
end
C.a_dob = exp(-C.omega*dt);
qb = q;
if ~(isfield(opt, 'fig8_heading') && opt.fig8_heading)
    qb.traj.yaw_amp = 0;            % heading held (WP-S, WP-N); opt.fig8_heading keeps the
end                                 % Phase 2 / WP-R figure-eight heading manoeuvre
C.qb = qb;
% take-off calibration sweeps (escape criterion): opt.cal_sweep = number of alternating
% +/-p.yaw.amp cycles at p.yaw.rate from q.traj.t_start (whole cycles end at psi0)
C.cal.on = isfield(opt, 'cal_sweep') && opt.cal_sweep > 0;
if C.cal.on
    C.cal.amp = p.yaw.amp;
    C.cal.rate = p.yaw.rate;
    if isfield(opt, 'cal_sweep_rate') && ~isempty(opt.cal_sweep_rate)
        C.cal.rate = opt.cal_sweep_rate;
    end
    C.cal.t0 = q.traj.t_start;
    C.cal.t1 = C.cal.t0 + opt.cal_sweep*4*C.cal.amp/C.cal.rate;
end
C.pre.on = isfield(opt, 'pre_sweep') && ~isempty(opt.pre_sweep) && opt.pre_sweep > 0;
if C.pre.on
    C.pre.t0 = t_loss - opt.pre_sweep;
    C.pre.amp = p.yaw.amp;
    C.pre.rate = p.yaw.rate;
    C.pre.psi_end = yaw_policy('alternating', opt.pre_sweep, C.psi0, C.pre.amp, C.pre.rate);
end
C.wb = w;
if isfield(opt, 'nn')
    C.nn = opt.nn;
end
if isfield(opt, 'dob')
    C.dob = opt.dob;
end

% --- initial state -------------------------------------------------------------------------
V0 = max(norm(C.wbar), C.V_min);
D = wpn_dryden2(V0, tm.h, max(C.sig, eps), C.Lw);
if wind_off || ~isempty(C.wd)
    D.L(:) = 0;
    xg = zeros(3, 1);
else
    xg = chol(D.P0 + 1e-300*eye(3), 'lower')*z_dry;
end
S.D = D;
S.k = 0;
wg = C.Rw*D.C*xg;
if ~isempty(C.wd)
    wg = C.wd(:, 1);
end
S.beta = p.gnss.sigma_h*z_init(3:4);
S.bgm = w.g1.bg_gm_sigma*z_gm;
if has_lvl
    S.bgm = w.lvl.bg_gm_sig0*z_gm;
end
S.bam = bam;
S.xt = [zeros(4, 1); p2d_trim_tilt(C.wbar + wg, C.psi0, tm); C.psi0; xg];
fd = p2d_drag(rot2d(C.psi0).'*(-C.wbar - wg), tm.drag);
f_body = [fd/tm.m; -tm.g*sqrt(1 + S.xt(5:6).'*S.xt(5:6))];
[~, sa] = imu_sigma(f_body, C);
[~, acc0] = p2d_imu(zeros(3, 1), f_body, ie, 0, zeros(3, 1), sa*z_init(5:6));
mag0 = wrap_pi(C.psi0 + C.d_psi + C.s_mag*z_init(7));
gnss0 = S.xt(1:2) + S.beta + C.s_gnss*z_init(8:9);
[S.x, S.P] = wpr_init(acc0, mag0, gnss0, em);
if C.aug
    S.x = [S.x; zeros(C.o.n - 23, 1)];
    S.P = blkdiag(S.P, C.o.P0x);
end
C.shadow = C.aug && isfield(opt, 'shadow_fej') && opt.shadow_fej;
if C.shadow
    S.xs = S.x;
    S.Ps = S.P;
    S.xsfe = S.x;
end
S.dob = repmat(rot2d(S.x(7))*(acc0 - S.x(8:9)), 1, numel(C.omega));
S.acc_sum = zeros(2, 1);
S.gyro_sum = zeros(3, 1);
S.th_sum = zeros(2, 1);
S.th_cmd = S.x(5:6);
S.buf = zeros(11, C.n_win);
S.dth = zeros(2, 1);
S.what = zeros(2, 1);
S.wg = wg;
S.am = acc0;
S.av = zeros(2, 1);
S.diverged = NaN;
S.n_skip = 0;

if train
    ns = floor(nk/C.n_s);
    S.log = struct('feat', zeros(11, ns), 'th_cmd', zeros(2, ns), 'psi_hat', zeros(1, ns), ...
        'v_hat', zeros(2, ns), 'kd_hat', zeros(2, ns), 'w_true', zeros(2, ns), ...
        'dob', zeros(2, numel(C.omega), ns), 'a_own', zeros(2, ns), 'post', false(1, ns));
    S = advance(S, nk, 'N2', C);
    out.log = S.log;
else
    S.log = struct('x_true', NaN(2, C.ntau), 'x_hat', NaN(2, C.ntau), 'P_diag', NaN(2, C.ntau), 'Ppp', NaN(2, 2, C.ntau), ...
        'p_ref', NaN(2, C.ntau), 'w_true', NaN(2, C.ntau), 'w_hat', NaN(2, C.ntau), 'dth', NaN(1, C.ntau));
    if C.shadow
        S.log.x_hat_s = NaN(2, C.ntau);
        S.log.Ppp_s = NaN(2, 2, C.ntau);
    end
    C.log_pre = isfield(opt, 'log_pre') && opt.log_pre;
    if C.log_pre
        S.pre = struct('t', (0:floor(k_det*dt)), 'x', NaN(23, floor(k_det*dt) + 1), 'xt', NaN(10, floor(k_det*dt) + 1), ...
            'w_true', NaN(2, floor(k_det*dt) + 1), 'th_cmd', NaN(2, floor(k_det*dt) + 1));
    end
    if C.log_nees
        nl = floor(k_det*dt) + 1;
        ng = floor((k_det - 1)/ge);
        nxs = numel(S.x);
        S.nees = struct('t', 0:nl - 1, 'x', NaN(nxs, nl), 'P', NaN(nxs, nxs, nl), 'xt', NaN(7, nl), ...
            'bg_true', NaN(3, nl), 't_nis', NaN(1, ng), 'nis', NaN(1, ng));
        S.nees.x(:, 1) = S.x;
        S.nees.P(:, :, 1) = S.P;
        S.nees.xt(:, 1) = S.xt(1:7);
        if isempty(C.bser)
            S.nees.bg_true(:, 1) = ie.bg0 + S.bgm;
        else
            S.nees.bg_true(:, 1) = ie.bg0 + C.bser(:, 1);
        end
    end
    abl = {};
    if isfield(opt, 'loss_ablate')
        abl = opt.loss_ablate;
    end
    if isempty(abl)
        T = advance(S, k_det, 'N2', C);
    else
        assert(isequal(opt.methods, {'N2'}), 'wpn_simulate:ablate', 'opt.loss_ablate: method N2 only');
        T0 = advance(S, k_loss, 'N2', C);
        T = advance(T0, k_det, 'N2', C);
        for i = 1:numel(abl)
            B = advance(loss_reset(T0, C, abl{i}), nk, 'N2', C);
            r = B.log;
            r.diverged = B.diverged;
            r.t = t_loss + n.log_tau;
            out.res_abl.(abl{i}) = r;
        end
    end
    if C.log_pre
        out.pre = T.pre;
    end
    if C.log_nees
        out.nees = T.nees;
    end
    if C.log_loss
        out.at_loss = T.at_loss;
    end
    methods = opt.methods;
    for i = 1:numel(methods)
        B = T;
        if any(strcmp(methods{i}, {'N4', 'N4b', 'N4c'}))
            B = nn_eval(B, C);
        end
        B = advance(B, nk, methods{i}, C);
        r = B.log;
        r.diverged = B.diverged;
        r.n_skip = B.n_skip;
        r.t = t_loss + n.log_tau;
        r.events = struct('t_loss', t_loss, 't_det', k_det*dt, 'yaw_triggers', [], 'retrodiction', []);
        out.res.(methods{i}) = r;
    end
end
out.seed = seed;
out.mode = mode;
out.t_loss = t_loss;
out.t_det = k_det*dt;
out.params = struct('imu', ie, 'u_drag', u_drag, 'u_gust', u_gust, 'D2_est', em.drag.D2, ...
    'wbar', C.wbar, 'sigma_u', C.sig, 'L', C.Lw, 'psi0', C.psi0, 'wind_off', wind_off);
if ~isempty(C.wd)
    out.params.wind_source = C.wsrc;
end
if train
    out.params.path = C.path;
end
end

function S = advance(S, k_end, method, C)
% Steps S.k + 1 .. k_end flown with the method (N2 = the shared stack).
dt = C.dt;
tm = C.tm;
em = C.em;
ie = C.ie;
ge = em.gnss_every;
o = C.o;
if strcmp(method, 'N3')
    o = C.o_consider;
end
for k = S.k + 1:k_end
    t0 = (k - 1)*dt;
    t1 = k*dt;
    if C.train
        ref = wpn_path_ref(t0, C.path);
    else
        ref = wpr_reference(t0, C.qb, C.wb, Inf);
        if C.cal.on && t0 >= C.cal.t0 && t0 < C.cal.t1
            [ref(7), ref(8)] = yaw_policy('alternating', t0 - C.cal.t0, C.psi0, C.cal.amp, C.cal.rate);
        end
        if C.pre.on && t0 >= C.pre.t0
            if t0 < C.t_loss
                [ref(7), ref(8)] = yaw_policy('alternating', t0 - C.pre.t0, C.psi0, C.pre.amp, C.pre.rate);
            else
                ref(7) = C.pre.psi_end;
                ref(8) = 0;
            end
        end
    end
    xh = S.x;
    emc = em;
    emc.drag.D2 = em.drag.D2*diag(xh(22:23));
    switch method
        case {'N2', 'N3'}
            [w_cmd, th] = wpn_controller(xh, ref, C.cm, emc, struct('mode', 'ekf'), zeros(2, 1));
        case 'N0'
            [w_cmd, th] = wpn_controller(xh, ref, C.cm, emc, struct('mode', 'wind', 'w', zeros(2, 1)), zeros(2, 1));
        case {'N1', 'N1c'}
            [w_cmd, th] = wpn_controller(xh, ref, C.cm, emc, struct('mode', 'dob', 'd', S.dob(:, 1)), zeros(2, 1));
        case {'N4', 'N4b', 'N4c'}
            [w_cmd, th] = wpn_controller(xh, ref, C.cm, emc, struct('mode', 'wind', 'w', zeros(2, 1)), ...
                rot2d(xh(7))*S.dth);
    end
    if ~all(isfinite(S.xt)) || ~all(isfinite(S.x)) || norm(S.xt(3:4)) > C.v_div
        if C.train
            error('wpn_simulate:diverged', 'Diverged at t = %.2f s: truth %s, estimate %s', t0, ...
                mat2str(S.xt.', 4), mat2str(S.x(1:16).', 4));
        end
        % test: the branch stops; its later errors count as infinite (criterion amendment 2)
        S.diverged = t0;
        S.k = k_end;
        return;
    end
    % truth: Dryden discretization follows the convection speed
    V = max(norm(S.xt(3:4) - C.wbar), C.V_min);
    if abs(V/S.D.V - 1) > C.V_band && C.sig > 0
        Dn = wpn_dryden2(V, tm.h, C.sig, C.Lw);
        S.D = Dn;
    end
    if isempty(C.wd)
        [S.xt, f_body, S.wg] = wpn_truth_step(S.xt, w_cmd, C.wbar, C.Rw, S.D, tm, C.Ndry(:, (k - 1)*C.nsub + (1:C.nsub)));
    else
        tt = (t0 + tm.h*(1:C.nsub))*C.wfs;
        i0 = floor(tt);
        fr = tt - i0;
        wsub = C.wd(:, i0 + 1).*(1 - fr) + C.wd(:, i0 + 2).*fr;
        [S.xt, f_body, S.wg] = wpn_truth_step(S.xt, w_cmd, C.wbar, C.Rw, S.D, tm, [], wsub);
    end
    S.fb = f_body;
    dT = C.dT_end*min(max((t1 - C.t_loss)/C.duration, 0), 1);
    [sg, sa] = imu_sigma(f_body, C);
    [gyro, acc] = p2d_imu(w_cmd, f_body, ie, dT, sg*C.Ngyro(:, k), sa*C.Nacc(:, k));
    if isempty(C.bser)
        bdr = S.bgm;
        gyro = gyro + S.bgm;
        S.bgm = C.a_gm*S.bgm + C.s_gm*C.Ngm(:, k);
    else
        bdr = C.bser(:, k);
        gyro = gyro + bdr;
    end
    if C.has_lvl
        acc = acc + S.bam;
        S.bam = C.a_am*S.bam + C.s_am*C.Nam(:, k);
    end
    S.beta = C.a_beta*S.beta + C.s_beta*C.Nbeta(:, k);
    mag = wrap_pi(S.xt(7) + C.d_psi + C.s_mag*C.Nmag(k));
    zg = [];
    if k < C.k_loss && mod(k, ge) == 0
        zg = S.xt(1:2) + S.beta + C.s_gnss*C.Ngnss(:, k);
    end
    if C.adapt_R
        % accelerometer noise + its own short-window variance (unmodelled turbulence drag)
        S.am = C.a_R*S.am + (1 - C.a_R)*acc;
        S.av = C.a_R*S.av + (1 - C.a_R)*(acc - S.am).^2;
        oR = o;
        oR.Ram(1:2, 1:2) = o.Ram(1:2, 1:2) + diag(S.av);
        [S.x, S.P] = wps_ekf_step(S.x, S.P, gyro, acc, mag, zg, em, oR);
    elseif C.aug
        [S.x, S.P, nis] = wps_ekf_step_aug(S.x, S.P, gyro, acc, mag, zg, em, o);
        if C.shadow
            [S.xs, S.Ps, ~, S.xsfe] = wps_ekf_step_fej(S.xs, S.Ps, S.xsfe, gyro, acc, mag, zg, em, o);
        end
        if C.log_nees && k <= C.k_det && ~isempty(zg)
            jg = k/ge;
            S.nees.t_nis(jg) = k*dt;
            S.nees.nis(jg) = nis;
        end
    elseif C.log_nees && k <= C.k_det
        [S.x, S.P, nis] = wps_ekf_step(S.x, S.P, gyro, acc, mag, zg, em, o);
        if ~isempty(zg)
            jg = k/ge;
            S.nees.t_nis(jg) = k*dt;
            S.nees.nis(jg) = nis;
        end
    else
        [S.x, S.P] = wps_ekf_step(S.x, S.P, gyro, acc, mag, zg, em, o);
    end
    % DOB: low-pass of the drag acceleration measured by the accelerometer (N-E)
    if ~isempty(C.omega)
        z = rot2d(S.x(7))*(acc - S.x(8:9));
        S.dob = C.a_dob.*S.dob + (1 - C.a_dob).*z;
    end
    S.acc_sum = S.acc_sum + acc;
    S.gyro_sum = S.gyro_sum + gyro;
    S.th_sum = S.th_sum + th;
    S.k = k;
    % 5 Hz samples: network inputs (heading frame), training log, network output
    if mod(k, C.n_s) == 0
        j = k/C.n_s;
        Rt = rot2d(S.x(7)).';
        thm = S.th_sum/C.n_s;
        f = [S.acc_sum/C.n_s; S.gyro_sum/C.n_s; Rt*S.x(5:6); Rt*S.x(3:4); Rt*thm];
        S.buf = [S.buf(:, 2:end), f];
        S.acc_sum(:) = 0;
        S.gyro_sum(:) = 0;
        S.th_sum(:) = 0;
        if C.train
            emk = em;
            emk.drag.D2 = em.drag.D2*diag(S.x(22:23));
            S.log.feat(:, j) = f;
            S.log.th_cmd(:, j) = thm;
            S.log.psi_hat(j) = S.x(7);
            S.log.v_hat(:, j) = S.x(3:4);
            S.log.kd_hat(:, j) = S.x(22:23);
            S.log.w_true(:, j) = C.wbar + S.wg;
            S.log.dob(:, :, j) = S.dob;
            S.log.a_own(:, j) = rot2d(S.x(7))*p2d_drag(Rt*S.x(3:4), emk.drag)/em.m;
            S.log.post(j) = k >= C.k_loss;
        elseif any(strcmp(method, {'N4', 'N4b', 'N4c'})) && k > C.k_det
            S = nn_eval(S, C);
        end
    end
    % 1 Hz wind pseudo-measurements of N1 and N4
    if k > C.k_det && mod(k - C.k_det, C.n_pseudo) == 0 && any(strcmp(method, {'N1', 'N4'}))
        emk = em;
        emk.drag.D2 = em.drag.D2*diag(S.x(22:23));
        R = rot2d(S.x(7));
        if strcmp(method, 'N1')
            fw = em.m*(R.'*S.dob(:, 1));
            Rp = C.dob.R;
        else
            fw = p2d_drag(R.'*S.x(3:4), emk.drag) - em.m*em.g*S.dth;
            Rp = C.nn.R;
        end
        vr = p2d_drag_inverse(fw, emk.drag, 5);
        S.what = S.x(3:4) - R*vr;
        if all(isfinite(S.what))
            [S.x, S.P] = wpn_wind_update(S.x, S.P, S.what, Rp);
        else
            S.n_skip = S.n_skip + 1;
        end
    end
    % t_loss snapshot (opt.log_loss, stage 2)
    if C.log_loss && k == C.k_loss
        L = struct('t', k*dt, 'x', S.x, 'P', S.P, 'xt', S.xt, 'bg_true', ie.bg0 + ie.cg*dT + bdr, ...
            'ba0', ie.ba0(1:2) + ie.ca(1:2)*dT + S.bam, 'ba_true', ie.ba0(1:2) + ie.ca(1:2)*dT + S.bam + ie.Sa(1:2, 3)*f_body(3), ...
            'w_true', C.wbar + S.wg, 'w_true10', NaN(2, 1));
        if ~isempty(C.wd)
            i1 = round(k*dt*C.wfs) + 1;
            L.w_true10 = mean(C.wd(:, max(1, i1 - round(10*C.wfs)):i1), 2);
        end
        S.at_loss = L;
    end
    % 1 Hz NEES log before t_det (opt.log_nees, stage 1): truth gyro bias = turn-on + thermal + drift
    if C.log_nees && mod(k, C.n_log) == 0 && k <= C.k_det
        j = k/C.n_log + 1;
        S.nees.x(:, j) = S.x;
        S.nees.P(:, :, j) = S.P;
        S.nees.xt(:, j) = S.xt(1:7);
        S.nees.bg_true(:, j) = ie.bg0 + ie.cg*dT + bdr;
    end
    % 1 Hz log before t_det (opt.log_pre, diagnostics)
    if C.log_pre && mod(k, C.n_log) == 0 && k <= C.k_det
        j = k/C.n_log + 1;
        S.pre.x(:, j) = S.x;
        S.pre.xt(:, j) = S.xt;
        S.pre.w_true(:, j) = C.wbar + S.wg;
        S.pre.th_cmd(:, j) = th;
    end
    % 1 Hz log after t_loss
    if ~C.train && k >= C.k_loss && mod(k - C.k_loss, C.n_log) == 0
        j = (k - C.k_loss)/C.n_log + 1;
        if j <= C.ntau
            S.log.x_true(:, j) = S.xt(1:2);
            S.log.x_hat(:, j) = S.x(1:2);
            S.log.P_diag(:, j) = [S.P(1, 1); S.P(2, 2)];
            S.log.Ppp(:, :, j) = S.P(1:2, 1:2);
            if C.shadow
                S.log.x_hat_s(:, j) = S.xs(1:2);
                S.log.Ppp_s(:, :, j) = S.Ps(1:2, 1:2);
            end
            refl = wpr_reference(t1, C.qb, C.wb, Inf);
            S.log.p_ref(:, j) = refl(1:2);
            S.log.w_true(:, j) = C.wbar + S.wg;
            switch method
                case {'N1', 'N4'}
                    S.log.w_hat(:, j) = S.what;
                case {'N1c', 'N4b', 'N4c'}
                    S.log.w_hat(:, j) = NaN;
                otherwise
                    S.log.w_hat(:, j) = S.x(13:14) + S.x(15:16);
            end
            S.log.dth(j) = norm(S.dth);
        end
    end
end
end

function S = nn_eval(S, C)
% Network output (heading frame) from the input window, bounded radially.
xb = S.buf;
if isfield(C.nn, 'idx')
    xb = xb(C.nn.idx, :);
end
y = wpn_nn_forward(C.nn.net, xb(:));
ny = norm(y);
if ny > C.nn.bound
    y = y*C.nn.bound/ny;
end
S.dth = y;
end

function [sg, sa] = imu_sigma(f_body, C)
% Per-sample white-noise std of gyroscope and accelerometer, with the optional motor vibration.
sg = C.s_gyro;
sa = C.s_acc;
if C.vib
    kv = (abs(f_body(3))/C.tm.g)^C.vib_exp;
    sg = sqrt(sg^2 + (C.vib_gyro*kv)^2);
    sa = sqrt(sa^2 + (C.vib_acc*kv)^2);
end
end

function S = loss_reset(S, C, what)
% Stage 3 truth ablation at t_loss: E0's estimate of the named states set to the truth.
switch what
    case 'wind'
        wt = C.wbar + S.wg;
        wl = C.wbar;
        if ~isempty(C.wd)
            i1 = round(S.k*C.dt*C.wfs) + 1;
            wl = mean(C.wd(:, max(1, i1 - round(10*C.wfs)):i1), 2);
        end
        S.x(13:14) = wl;
        S.x(15:16) = wt - wl;
    case 'tilt_ba'
        S.x(5:6) = S.xt(5:6);
        S.x(8:9) = C.ie.ba0(1:2) + S.bam + C.ie.Sa(1:2, 3)*S.fb(3);   % dT = 0 at t_loss
    case 'vel'
        S.x(3:4) = S.xt(3:4);
    case 'all'
        S = loss_reset(loss_reset(loss_reset(S, C, 'wind'), C, 'tilt_ba'), C, 'vel');
    otherwise
        error('wpn_simulate:ablate', 'Unknown ablation ''%s''.', what);
end
end
