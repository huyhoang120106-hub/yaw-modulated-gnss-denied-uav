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
%   opt.gnss_vel = true (stage G1, analysis/staged/env/G1_criteria.md): a GNSS velocity (Doppler)
%     measurement at every GNSS fix, truth NED velocity + white noise of per-axis std drawn uniform per
%     flight in n.gnss_vel.sigma_range (draws after every other draw). The EKFs do not fuse it; E1g / E2 use it
%     for their gust / wind-law samples and their drag calibration (E1G_POST); with the ENV
%     training log (opt.env.train_log) it is appended as rows 20:21 (NaN between fixes), with E0's
%     heading as row 22. Absent: the flight and its draws are unchanged.
%   opt.mission (test mode, method N2 with opt.e0_aug; stage P2, analysis/staged/P2_criteria.md):
%     struct v, tilt_max (tan of the tilt limit), W, T_cal, horizon, T_extra, va_max, tol, grid,
%     return_mode ('none', 'bisect', 'grid', 'grid_full'), oracles, reenter_max. GNSS is denied
%     while the true along-track position is at or beyond the entry edge s_e (true position at
%     t_loss). Returns out.mis (MISSION_RUN): safe zone lengths L*_cross and L*_return for S0
%     (from t_loss) and, per W and T_cal, S1 / S2 (turn back at the first loss, hover with GNSS
%     for T_cal, heading held / alternating sweep, re-enter) and the oracles O1-O3 on the S1
%     re-entry state. Absent: flight unchanged.
%   opt.mission.shadow (stage A1d): struct base (A1B_PARAMS-like, dt = the shadow step),
%     consider, t_s: the A1c linear filter (d) runs as a shadow estimator from t_s (flight
%     unchanged); 'cross' branches then record L_lin, the true depth at the shadow's first
%     1 Hz violation, and stop when both E0 and the shadow have violated (or at the horizon).
%     opt.mission.shadow_only: only the S0 branches (no return, no re-entry).
%     opt.mission.shadow.control = true (stage A1e): from t_s the controller uses the linear
%     filter's position, velocity, tilt and wind (heading and drag scale from E0).
%   opt.mission.shadow.e0_drag = true (stage B1): the linear filter takes E0's drag model at t_s.
%   opt.mission.shadow.relin = 'loss' | 'nl', T_rl [s] (stage B1-diag): operating-point refresh
%     at t_loss, or drag at the current estimate each block with a refresh every T_rl;
%     shadow.base.D1 set: the filter's drag law is linear (oracle V3).
%   Stage R0 (ERR): opt.wind_det = struct(speed, sigma, sigma_floor): steady mean wind of that
%     speed, direction uniform per seed, Dryden sigma (E0's gust sigma >= sigma_floor);
%     opt.dT_truth: truth thermal ramp after t_loss [degC]; opt.mission.post_sweep =
%     struct(delay, amp, rate): alternating yaw sweeps from t_det + delay on the S0 branch.
%   Stage C1: opt.mission.strategies (subset of 'S1', 'S2', 'S2H', 'S2R'; default S1 / S2) and
%     opt.mission.T_settle [s] (S2R): S2H sweeps whole periods ending at psi0 at the entry, S2R
%     whole periods from the hover start then holds psi0 for at least T_settle; entry_err adds
%     heading, velocity and drag-scale diagnostics.
%   Stage ENV (analysis/PLAN_ENV.md): opt.env = struct(bank, truth_ctrl): estimators of the cell
%     list bank ('std', 'ins', 'hold', 'kd', 'cons15', 'lin'; ENV_MEMBER) run on the same sensor
%     stream as E0; truth_ctrl flies the controller on the truth (open-loop evaluation). The S0
%     branch then returns o.env: t, distance d since t_loss and deviations e (row 1 E0, then the
%     bank) at 1 Hz. opt.mission.post_sweep.mode 'turn': one heading change of amp, then held.
%     opt.env.e_stop [m]: a branch ends once every estimator deviates more. opt.mission.yaw_set =
%     struct array (name, post_sweep): one S0 branch per yaw factor from the state at t_loss.
%     A bank member beyond e_stop is no longer flown (logged NaN after its first value beyond).
%   Stage ENV0b: bank member 'kdnn' (E0-kd with the learned drag residual opt.env.nn = struct(net,
%     box), ENV_EKF_STEP_NN, whole flight); opt.env.train_log [s]: GNSS-phase training samples
%     o.env.tr = [t; vr_hat; y; vg; yg; vr_true; r_true; acc; b_a_hat] (ENV_TRAIN_SAMPLE) every train_log
%     seconds (rows 14:17, acc and b_a_hat, added for stage TI-1; rows 18:19, the truth wind C.wbar + S.wg
%     (NED, evaluation only), added for stage TI-2; rows 1:17 unchanged).
%   Stage ENV1b: members 'kdall' (drag scale estimated over the whole flight, VDM-style baseline),
%     'kdwin' / 'kdbnd' / 'kdnis' (released at detection, then held after T_win / projected onto bound
%     / updated only while the accelerometer NIS EMA (time constant nis_tau) exceeds nis_ratio x its
%     value at detection), with opt.env.kdvar = struct(T_win, bound, nis_tau, nis_ratio); o.env.kd logs
%     the drag scales (E0, then
%     the bank, 2 rows each), o.env.gate the kdnis release state and o.env.nis its NIS EMA relative to
%     detection (one row per bank member) at 1 Hz after t_loss.
%   Stage ENV-H: o.env.sw (10 rows, 1 Hz after t_loss, main filter only): Ia (2), Iw (2), Iwt (2), wind
%     error (2), position error (2); Ia / Iw = integrals since t_loss of the air-velocity / wind error,
%     Iwt = integral of the true wind change since t_loss; o.env.ep0 / ew0 / wt0 at t_loss. Logging only.
%   Stage ENV1c: members 'kdg025' / 'kdg05' / 'kdg2' / 'kdg4' (kdall with the gust-state intensity
%     x 0.25 / 0.5 / 2 / 4) and 'kdgm' (moment-matched mixture of kdall and the kdg* components, weights
%     from their innovation log-likelihoods summed up to detection, then frozen; ENV_MIX); the components
%     are flown to the branch end. o.env.wgm / llgm: the weights / sums at detection (component order of
%     the bank); o.env.ev (2 rows) and o.env.Pp (3 rows: P_NN, P_NE, P_EE) per estimator (E0, then the
%     bank) at 1 Hz after t_loss: position error and covariance.
%   Stage C3: opt.mission.oracle_split adds O1m / O1g on the S1 entry (LOSS_RESET 'wind_mean' /
%     'wind_gust': only the low-pass mean, or only the gust state, set to the truth).
%   Stage C2: strategy 'S3' (cruise leg: back along the course at v for about T_cal / 2, reverse,
%     forward at v through the hover point into the entry; heading held); opt.drag_bias
%     multiplies the estimator's D2 (fixed conservative drag, WPN_E0_CONS).
%   Stage E3: opt.kd_release (WPN_E0_KD): E0's consider states opt.e0_consider (drag scale k_d)
%     are estimated from t_det on (keep mask set to 1); before t_det E0-std is unchanged.
%   Stage E2: opt.mission.post_sweep.duration [s] (finite burst; default Inf);
%     opt.mission.s0_oracle = 'tilt_ba' | 'wind' | 'all': the S0 branch starts from LOSS_RESET of
%     the t_loss state (E0's estimate of those states set to the truth, P unchanged).
%   opt.mission.shadow.mixed = struct(share, V_ref, rD1, rD2) (stage B1g): mixed drag law in the
%     linear filter, D1 and D2 estimated. opt.truth_drag = struct(share, V_ref): mixed truth.
%   Stage E1 (ERR): opt.wind_spec = struct(speed, sigma, model, L_scale, n_tau, fs, seed_offset,
%     ramp [t0 T] from t_loss + ramp_dw [dw angle], dgust [A d t0 angle]): GUST_SERIES2 truth series
%     (angles relative to the mean direction); the filter's gust model uses speed / sigma (floored
%     by opt.wind_det.sigma_floor if given).
%   opt.truth_drag = 'linear' (stage B1): the truth uses CB's linear drag fit (estimators keep
%     their quadratic model).
%   opt.wind_stats (test mode, stage P2 moderate class): struct days, rec (cell of [speed,
%     from-direction rad, sigma_u] rows of measured 15-min records); one record per seed
%     (day from u_wind(3), record from u_wind(2)) sets the Dryden truth mean wind and sigma_u;
%     the estimator keeps its nominal gust settings.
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
    if isfield(opt, 'mission') && ~isempty(opt.mission)
        T_draw = n.t_loss_range(2) + opt.mission.T_extra;   % mission branches outlast the outage
    end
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
C.gv = isfield(opt, 'gnss_vel') && opt.gnss_vel;
if C.gv
    % stage G1: GNSS velocity (Doppler) noise, drawn after every other draw (other runs unchanged)
    u_gv = stream_rand(rs, 1, 1);
    C.Ngv = stream_randn(rs, 2, nkd);
    C.s_gv = n.gnss_vel.sigma_range(1) + u_gv*(n.gnss_vel.sigma_range(2) - n.gnss_vel.sigma_range(1));
end
C.td = isfield(opt, 'truth_drag_draw') && ~isempty(opt.truth_drag_draw);
if C.td
    % stage DR: per-seed truth drag law, linear share per axis drawn uniform in opt.truth_drag_draw.range
    % at V_ref (B2a), drawn after every other draw (other runs unchanged)
    u_td = stream_rand(rs, 2, 1);
end
C.vr = isfield(opt, 'vib_real') && ~isempty(opt.vib_real);
if C.vr
    % stage V1: real coloured vibration (RV2 healthy vehicles, high-passed accelerometer series, replayed one
    % sample per step), the vehicle drawn per seed from opt.vib_real.group and a start offset; drawn after
    % every other draw (other runs unchanged)
    assert(~(isfield(opt, 'vib') && opt.vib > 0), 'wpn_simulate:vib', 'opt.vib and opt.vib_real are exclusive');
    u_vr = stream_rand(rs, 2, 1);
    gvr = opt.vib_real.group;
    C.vr_iv = gvr(1 + min(floor(u_vr(1)*numel(gvr)), numel(gvr) - 1));
    C.vrH = opt.vib_real.lib{C.vr_iv};
    C.vr_off = floor(u_vr(2)*size(C.vrH, 2));
    if isfield(opt, 'draws_only') && opt.draws_only
        out = struct('vr_vehicle', C.vr_iv, 'vr_off', C.vr_off);   % check of the draw only (no flight)
        return;
    end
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
if ~train && isfield(opt, 'wind_det') && ~isempty(opt.wind_det)
    % stage R0 (ERR): deterministic steady mean wind, direction uniform per seed, Dryden sigma
    spd = opt.wind_det.speed;
    sig = opt.wind_det.sigma;
    chi = 2*pi*u_wind(2);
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
if ~train && isfield(opt, 'wind_spec') && ~isempty(opt.wind_spec)
    % stage E1 (ERR): synthetic truth series (GUST_SERIES2) on its own stream (seed + spec.seed_offset):
    % mean of spec.speed along the seed's uniform direction, turbulence sigma / model with length
    % spec.L_scale x MIL L, ramp / 1 - cos gust timed from t_loss with directions relative to the
    % mean, Taylor speed = mission airspeed against the mean. The filter keeps its nominal models.
    Ws = opt.wind_spec;
    spd = Ws.speed;
    sig = Ws.sigma;
    chi = 2*pi*u_wind(2);
    e1 = [cos(chi); sin(chi)];
    Rc = [e1, [-e1(2); e1(1)]];
    Lw = mil_low_altitude(alt, p.wind.mil);
    sp = struct('mean', spd*e1, 'model', Ws.model, 'sigma', sig, 'L', Ws.L_scale*Lw, ...
        'V', max(norm(opt.mission.v*[cos(w.course); sin(w.course)] - spd*e1), n.V_min), 'n_tau', Ws.n_tau);
    if isfield(Ws, 'ramp') && ~isempty(Ws.ramp)
        sp.ramp = [0, t_loss + Ws.ramp(1), Ws.ramp(2)];
        sp.ramp_dw = Rc*(Ws.ramp_dw(1)*[cos(Ws.ramp_dw(2)); sin(Ws.ramp_dw(2))]);
    end
    if isfield(Ws, 'dgust') && ~isempty(Ws.dgust)
        sp.dgust = [Ws.dgust(1), Ws.dgust(2), t_loss + Ws.dgust(3)];
        sp.dgust_dir = Rc*[cos(Ws.dgust(4)); sin(Ws.dgust(4))];
    end
    W = gust_series2(sp, Ws.fs, T_draw, rand_stream(seed + Ws.seed_offset));
    C.wd = W.w{1};
    C.wfs = W.fs;
    C.wbar = zeros(2, 1);
    C.sig = 0;
    C.wsrc = struct('file', 'gust_series2', 'start', 1, 'fs', W.fs, 'spec', sp);
    opt.tau_truth = sp.L/sp.V;      % stage ENV-F: the truth turbulence's Taylor time constant (kdtau oracle)
end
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
if ~train && isfield(opt, 'wind_seg') && ~isempty(opt.wind_seg)
    % PLAN_v5 S3: one measured wind segment of the WD bank (horizontal part, toward N / E, m/s), from the
    % segment's start; the last sample is held for the 2 samples the draw adds. The filters keep their nominal
    % gust prior (as with the measured light wind, opt.wind_data)
    Wg = opt.wind_seg;
    nseg = round(T_draw*Wg.fs) + 2;
    wd = Wg.w(:, 1:min(size(Wg.w, 2), nseg));
    assert(size(wd, 2) >= nseg - 2, 'wpn_simulate:wind_seg', 'the segment is shorter than the draw (%d < %d samples)', ...
        size(wd, 2), nseg - 2);
    C.wd = [wd, repmat(wd(:, end), 1, nseg - size(wd, 2))];
    C.wfs = Wg.fs;
    C.wbar = zeros(2, 1);
    C.sig = 0;
    C.wsrc = struct('file', Wg.file, 'seg', Wg.seg, 'fs', Wg.fs);
end
if ~train && isfield(opt, 'wind_stats') && ~isempty(opt.wind_stats)
    % stage P2 moderate class: Dryden truth driven by one measured 15-min record (WFIP2 b0)
    Ws = opt.wind_stats;
    iday = floor(u_wind(3)*numel(Ws.rec)) + 1;
    Rr = Ws.rec{iday};
    irec = floor(u_wind(2)*size(Rr, 1)) + 1;
    chi_w = Rr(irec, 2) + pi;       % the record gives the from-direction
    C.wbar = Rr(irec, 1)*[cos(chi_w); sin(chi_w)];
    C.Rw = [cos(chi_w), -sin(chi_w); sin(chi_w), cos(chi_w)];
    C.sig = Rr(irec, 3);
    C.wsrc = struct('day', Ws.days{iday}, 'record', irec, 'speed', Rr(irec, 1), 'dir_from', Rr(irec, 2), ...
        'sigma', Rr(irec, 3));
end
C.V_min = n.V_min;
C.V_band = n.V_band;
% estimator gust model from the flight's nominal wind (criterion), same with wind_off
p.proto2d.gust.sigma = sig;
if isfield(opt, 'wind_det') && ~isempty(opt.wind_det) && isfield(opt.wind_det, 'sigma_floor')
    p.proto2d.gust.sigma = max(sig, opt.wind_det.sigma_floor);   % R0: the filter never assumes no gusts
end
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
if isfield(opt, 'drag_bias') && ~isempty(opt.drag_bias)
    em.drag.D2 = em.drag.D2*opt.drag_bias;   % stage C2: fixed conservative drag in the estimator (WPN_E0_CONS)
end
ge = em.gnss_every;
k_det = ceil(k_loss/ge)*ge;
tm = p2d_truth_model(p);
if isfield(opt, 'truth_drag') && ischar(opt.truth_drag) && strcmp(opt.truth_drag, 'linear')
    tm.drag.D1 = p.drag.linear_fit.D1(1:2, 1:2);   % stage B1: CB's linear fit as the truth drag
    tm.drag.D2 = zeros(2);
elseif C.td
    % stage DR: mixed truth as B1g, with the share drawn per seed and per axis
    td = opt.truth_drag_draw;
    sh = td.range(1) + u_td*(td.range(2) - td.range(1));
    Mt = diag(tm.drag.D2);
    tm.drag.D1 = diag(sh.*Mt*td.V_ref);
    tm.drag.D2 = diag((1 - sh).*Mt);
elseif isfield(opt, 'truth_drag') && isstruct(opt.truth_drag)
    % stage B1g: mixed truth, share s at V_ref of the CB magnitude: D1 = s M V_ref, D2 = (1 - s) M
    Mt = diag(tm.drag.D2);
    tm.drag.D1 = diag(opt.truth_drag.share(:).*Mt*opt.truth_drag.V_ref);
    tm.drag.D2 = diag((1 - opt.truth_drag.share(:)).*Mt);
end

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
if isfield(opt, 'dT_truth') && ~isempty(opt.dT_truth)
    C.dT_end = opt.dT_truth;        % stage R0: truth thermal ramp after t_loss (E0 keeps its tuning)
end
C.duration = p.outage.duration;
C.kd_release = isfield(opt, 'kd_release') && opt.kd_release;   % stage E3 (E0-kd, WPN_E0_KD)
C.kd_hold = false;                  % stage ENV-E (main 'kdhold'): drag scale held from detection on
C.main_mix = false;                 % stage ENV-G (main 'khgm'): the controller flies on the khgm mixture mean
C.main_bank = 0;                    % stage G3 (main 'e1g'): index of the bank member that flies the vehicle (0: none)
C.kd_ix = [];
if C.kd_release
    C.kd_ix = opt.e0_consider;
end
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
C.qb0 = qb;                         % the figure-eight as designed (stages M8 / NM fly it after the return)
C.f8yaw = [q.traj.yaw_amp, q.traj.yaw_cycles];   % stage YC: the designed figure-eight heading manoeuvre (amplitude [rad],
                                    % cycles per loop; params_default q.traj), flown after the return when asked
if isfield(opt, 'no_fig8') && opt.no_fig8
    qb.traj.amp = 0;                % stage NM: no figure-eight before the loss (normal mission: hover, then the
end                                 % straight leg); the advisor's principle (NM_criteria.md)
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
C.mis.on = ~train && isfield(opt, 'mission') && ~isempty(opt.mission);
C.mis.yaw_mode = 'alternating';
if C.mis.on
    C.wb.V = opt.mission.v;
    C.cm.tilt_max = opt.mission.tilt_max;
    C.mis.v = opt.mission.v;
    C.mis.T_ramp = w.T_ramp;
    C.mis.T_rev = 2*w.T_ramp;
    C.mis.amp = p.yaw.amp;
    C.mis.rate = p.yaw.rate;
    if isfield(opt.mission, 'post_sweep') && ~isempty(opt.mission.post_sweep)
        C.mis.amp = opt.mission.post_sweep.amp;     % stage R0 / E1: sweep design
        C.mis.rate = opt.mission.post_sweep.rate;
        if isfield(opt.mission.post_sweep, 'mode') && ~isempty(opt.mission.post_sweep.mode)
            C.mis.yaw_mode = opt.mission.post_sweep.mode;   % stage ENV: 'alternating' | 'turn'
        end
    end
    C.mis.k_hor = round(opt.mission.horizon/dt);
    C.mis.relearn = isfield(opt.mission, 'relearn') && ~isempty(opt.mission.relearn) && opt.mission.relearn;
end
C.lin.on = C.mis.on && isfield(opt.mission, 'shadow') && isstruct(opt.mission.shadow);
if C.lin.on
    C.lin.base = opt.mission.shadow.base;
    C.lin.consider = opt.mission.shadow.consider;
    C.lin.t_s = opt.mission.shadow.t_s;
    C.lin.n_l = round(C.lin.base.dt/dt);
    C.lin.ctrl = isfield(opt.mission.shadow, 'control') && opt.mission.shadow.control;
    C.lin.e0_drag = isfield(opt.mission.shadow, 'e0_drag') && opt.mission.shadow.e0_drag;
    C.lin.relin = '';
    if isfield(opt.mission.shadow, 'relin') && ~isempty(opt.mission.shadow.relin)
        C.lin.relin = opt.mission.shadow.relin;     % stage B1-diag: 'loss' or 'nl'
    end
    C.lin.mixed = isfield(opt.mission.shadow, 'mixed') && isstruct(opt.mission.shadow.mixed);
    if C.lin.mixed
        C.lin.mix = opt.mission.shadow.mixed;       % stage B1g: share, V_ref, rD1, rD2
    end
    C.lin.n_rl = 1;
    if isfield(opt.mission.shadow, 'T_rl')
        C.lin.n_rl = round(opt.mission.shadow.T_rl/C.lin.base.dt);   % refresh period in blocks
    end
end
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
acc0 = acc0 + bam;                  % as every later reading (zero without the level-flight bias walk)
mag0 = wrap_pi(C.psi0 + C.d_psi + C.s_mag*z_init(7));
gnss0 = S.xt(1:2) + S.beta + C.s_gnss*z_init(8:9);
[S.x, S.P] = wpr_init(acc0, mag0, gnss0, em);
if C.aug
    S.x = [S.x; zeros(C.o.n - 23, 1)];
    S.P = blkdiag(S.P, C.o.P0x);
end
% stage ENV (analysis/PLAN_ENV.md): bank of estimators on the same sensor stream
C.env = struct('on', false, 'truth_ctrl', false, 'kd_true', [1; 1], 'e_stop', Inf);
C.bank = struct('name', {}, 'em', {}, 'o', {}, 'post', {}, 'same', {}, 'nn', {}, 'gm', {}, 'mix', {}, 'e1', {}, 'ak', {});
C.e1_ix = 0;                        % stage E1a: index of the E1g bank member (0: none)
C.env.tr_every = 0;
if isfield(opt, 'env') && ~isempty(opt.env)
    assert(C.aug, 'wpn_simulate:env', 'opt.env needs the E0-std (aug) stack');
    C.env.on = true;
    C.env.truth_ctrl = opt.env.truth_ctrl;
    C.env.kd_true = diag(tm.drag.D2)./diag(em.drag.D2);
    if isfield(opt.env, 'e_stop') && ~isempty(opt.env.e_stop)
        C.env.e_stop = opt.env.e_stop;   % [m] branch ends once every estimator deviates more (PLAN_ENV)
    end
    C.kd_ix_env = opt.e0_consider;  % E0-std's drag-scale consider states (released by 'kd')
    C.env.kdvar = [];
    if isfield(opt.env, 'kdvar') && ~isempty(opt.env.kdvar)
        C.env.kdvar = opt.env.kdvar;  % stage ENV1b: T_win [s], bound [lo hi], nis_tau [s], nis_ratio
    end
    if any(ismember(opt.env.bank, {'kdwin', 'kdbnd', 'kdnis'}))
        assert(~isempty(C.env.kdvar), 'wpn_simulate:env', 'opt.env.kdvar needed for kdwin / kdbnd / kdnis');
        C.env.a_nis = exp(-dt/C.env.kdvar.nis_tau);   % EMA factor of the accelerometer NIS (kdnis)
    end
    for ib = 1:numel(opt.env.bank)
        [emb, ob, post, x0, P0, same] = env_member(opt.env.bank{ib}, em, C.o, S.x, S.P, p, opt);
        if isfield(opt.env, 'ram_sd') && ~isempty(opt.env.ram_sd)
            % stage RN sweep (RN_criteria.md): the drag-measurement model error of this run's members set to ram_sd
            % (per sample, white, on top of the datasheet noise) instead of params_default e.acc_model_sigma
            ob.Ram(1:2, 1:2) = (p.imu.acc.noise_density^2/em.dt + opt.env.ram_sd^2)*eye(2);
        end
        if isfield(opt.env, 'sd') && opt.env.sd
            % stage B2 (B2_criteria.md): every member of the run predicts its velocity strapdown (EKF_SD_PREDICT), the
            % drag model fused once, as a measurement; sd_qa the accelerometer's own per-sample variance (E1G_PRE raises
            % it by the vibration estimate)
            ob.sd = true;
            ob.sd_qa = p.imu.acc.noise_density^2/em.dt*ones(2, 1);
        end
        C.bank(ib) = struct('name', opt.env.bank{ib}, 'em', emb, 'o', ob, 'post', post, 'same', same, ...
            'nn', isfield(ob, 'nn'), 'gm', isfield(ob, 'gm_f'), 'mix', strcmp(post, 'mix'), 'e1', isfield(ob, 'e1'), ...
            'ak', isfield(ob, 'akf'));   % ak: stage G3e, a published noise-adaptive block (AKF_EKF_STEP)
        S.bank(ib) = struct('x', x0, 'P', P0, 'out', false, 'nis', 2, 'gate', false, 'nis_ref', NaN, ...
            'll', 0, 'e1', [], 'ak', []);   % nis: EMA (starts at its dof); ll: summed log-likelihood up to detection (ENV1c)
        if C.bank(ib).ak
            S.bank(ib).ak = akf_init(ob.akf, ob.Ram, emb.R_gnss, ob.n);   % stage G3e: IAE / VB-AKF state
        end
        if C.bank(ib).e1
            % stage E1a: E1g state of blocks 2 and requirement 5 (E1G_PRE / E1G_POST)
            S.bank(ib).e1 = struct('g', ob.e1, 'oc', ob, 'dn', [0; 0], 'ap', [NaN; NaN], 'sv', [0; 0], ...
                'sb', [0; 0], 'ns', 0, 'as', [0; 0], 'nb', 0, 'kf', NaN, 'uf', [NaN; NaN], 'T', zeros(1, 0), ...
                'U', zeros(2, 0), 'A', zeros(2, 0), 's', NaN, 'abst', false, 'tu', -Inf, 'em', emb, ...
                'cal', [], 'cal_new', false, 'Uc', zeros(2, 0), 'Pc', zeros(1, 0), 'Ac', zeros(2, 0), 'Wc', zeros(2, 0), 'Tc', zeros(1, 0), 'wf', [NaN; NaN], ...
                'e2_t', zeros(1, 0), 'e2_W', zeros(2, 0), 'e2_Va', zeros(2, 0), 'e2_F', zeros(2, 0), 'e2_U', zeros(2, 0), 'e2_P', zeros(1, 0), 'e2_tl', -Inf, 'e2_law', [], 'e2_va', [NaN; NaN], ...
                'un', [NaN; NaN], 'pf', NaN, 'Tg', NaN, 'bs', [0; 0], 'bn', 0, 'bm', NaN(2, 2), 'dnb', [0; 0], ...
                'rh', [], 'rs', [], 'rn', 0, 'rnext', NaN, 'rlog', [], 'vd', zeros(2, numel(ob.e1.reh_chk)), ...
                'vq', zeros(1, numel(ob.e1.reh_chk)), 'cum', [0; 0], 'real', [], 'rc', 1, 'psi_loss', NaN, ...
                'Wt', zeros(2, 0), 'Wtt', zeros(1, 0));   % Wt, Wtt: stage CE3 oracle, truth wind series (never read by a filter)   % rh, rs, rn, rnext, rlog: stage RH rehearsals (REH_STEP)   % bs, bn, bm:
                                    % stage V2 (E1j) block sums, count and the last two block means   % stage DR: em (its drag model) and the calibration data;
                                    % Tg: stage O2 (E1h), the measured gust time constant
        end
    end
    C.e1_ix = find([C.bank.e1], 1);
    if isempty(C.e1_ix)
        C.e1_ix = 0;
    end
    % stage ENV-D (closed-loop diagnostic): the main filter (the one that feeds the controller when
    % truth_ctrl is false) configured as kdall; the bank was built from the E0-std constants above
    if isfield(opt.env, 'main') && ~isempty(opt.env.main) && ~strcmp(opt.env.main, 'std')
        switch opt.env.main
            case 'kdall'            % drag scale estimated over the whole flight
                assert(~any([C.bank.same]), 'wpn_simulate:env', 'main kdall: no bank member copied from the main filter');
                C.o.keep(opt.e0_consider) = 1;
            case 'kdhold'           % ENV-E: drag scale estimated while GNSS is available, held from detection on
                assert(~any([C.bank.same]), 'wpn_simulate:env', 'main kdhold: no bank member copied from the main filter');
                C.o.keep(opt.e0_consider) = 1;
                C.kd_hold = true;
                C.kd_ix = opt.e0_consider;
            case 'kd'               % drag scale released at detection (E0 up to detection: copies stay valid)
                C.kd_release = true;
                C.kd_ix = opt.e0_consider;
            case 'khgm'             % ENV-G: the khgm mixture (drag scale held, gust intensity from the GNSS
                                    % phase) flies the vehicle; the main filter E0 is passive
                assert(any([C.bank.mix]), 'wpn_simulate:env', 'main khgm: khgm and its khg* components in the bank');
                C.main_mix = true;
            case {'e1g', 'e1h', 'e1hg', 'e1hn', 'e1hr', 'e1hd', 'e1hdc', 'e1he', 'e1hdo_d', 'e1hdo_dwb', 'e1hdo_dg', 'e1i', 'e1j', 'e1k', 'e1ho_d', 'e1ho_w', 'e1ho_n', 'e1ho_a', 'e1ho_dw', 'e1ho_dwb', 'e1hqw3', 'e1hqw10', 'e1hqv3', 'e1hqv10', 'e1hqwv3', 'e2', 'e2d', 'e2o', 'e2oi', 'e2of', 'e2od', 'e2ow', 'e2s', 'e2r', 'e2m', 'e2c', 'e2cf', 'e2oy', 'e2k1', 'e2k4', 'e2k8', 'e2b1', 'e2b2', 'e2b8', 'e2bc', 'e2cm', 'e2cm20', 'e2c60', 'e2cmw', 'e0cm', 'e0c', 'kdc', 'e0p', 'kdv', 'linc', 'crc', 'iaer', 'iaert', 'iaeq', 'iaeqt', 'vb', 'vbt'}
                                    % stage G3 / G3b / G3c / G3d / G3e: that bank member (flown from take-off) flies the
                                    % vehicle; the main filter E0 is passive
                C.main_bank = find(strcmp({C.bank.name}, opt.env.main), 1);
                assert(~isempty(C.main_bank), 'wpn_simulate:env', 'main %s: %s in the bank', opt.env.main, opt.env.main);
            case 'khgc'             % stage G3b: the khgm+ mixture flies the vehicle (as khgm)
                assert(any([C.bank.mix]), 'wpn_simulate:env', 'main khgc: khgc and its khc* components in the bank');
                C.main_mix = true;
            case 'cons15'           % fixed drag x 1.5 (the controller's drag model follows the filter's)
                assert(~any([C.bank.same]), 'wpn_simulate:env', 'main cons15: no bank member copied from the main filter');
                kp = C.o.keep;
                C.em.drag.D2 = C.em.drag.D2*1.5;
                C.o = wps_ekf_consts_aug(C.em, struct('qc', 0, 'mag3', false), opt.e0_aug);
                C.o.keep = kp;
            otherwise
                error('wpn_simulate:env', 'Unknown main filter %s.', opt.env.main);
        end
    end
    % stage ENV1c: 'kdgm' mixes the gust-model components ('kdall' and 'kdg*', flown from the start);
    % the components are then flown to the end of the branch (never stopped at e_stop)
    C.env.mix = any([C.bank.mix]);
    if C.env.mix
        assert(sum([C.bank.gm]) >= 2, 'wpn_simulate:env', 'kdgm needs the gust-model components in the bank');
    end
    S.env = struct('p0', [NaN; NaN], 't', [], 'd', [], 'e', zeros(numel(C.bank) + 1, 0), 'psi', [], ...
        'rate_max', 0, 'psi_prev', NaN, 't_det', C.k_det*dt - C.t_loss, 'psi0', C.psi0, 'out', false, ...
        'tr', zeros(19 + 3*C.gv + 11*(C.e1_ix > 0), 0), 'kd', zeros(2*(numel(C.bank) + 1), 0), 'gate', false(numel(C.bank), 0), ...
        'nis', zeros(numel(C.bank), 0), 'Pp', zeros(3*(numel(C.bank) + 1), 0), ...
        'ev', zeros(2*(numel(C.bank) + 1), 0), 'wgm', [], 'llgm', [], ...
        'ep0', [NaN; NaN], 'ew0', [NaN; NaN], 'wt0', [NaN; NaN], 'Ia', [0; 0], 'Iw', [0; 0], 'Iwt', [0; 0], ...
        'sw', zeros(10, 0), 'e1cal', [], 'akf', [], 'akf60', [], 'e1w', [], 'vt0', [], 'em0', [], 'dn0', [], 'ewl', [], 'ewl_or', [], 'ram0', [], 'gust0', [], 'reh', [], 'ewf0', [], 'ewfmax', [], 'ls_n', [], 'ls_dw', zeros(2, 0), 'e2obs', [], 'pt', zeros(2, 0));   % ewf0, ewfmax: stage OB, oracle wind error at / through the final-pass loss   % e1w: stage O2, the flying E1g / E1h
                                    % member's gust model at the loss [sigma; tau]   % e1cal: stage DR, E1g's drag calibration;
                                    % akf / akf60: stage G3e, the flying member's adapted noise at the loss / 60 s after
    if isfield(opt.env, 'train_log') && ~isempty(opt.env.train_log)
        C.env.tr_every = round(opt.env.train_log/dt);   % stage ENV0b: GNSS-phase residual log period
    end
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
S.klp = NaN;                        % stage MR: the step the previous outage began, and the step GNSS came back
S.kreg = NaN;
S.kl = C.k_loss;                    % stage MR: the step the current GNSS outage began (Inf while GNSS is back); fixed
                                    % at k_loss unless the mission re-learns and re-enters (opt.mission.relearn)
S.n_skip = 0;
if C.mis.on
    S.mis = struct('s_e', Inf, 't_sw', Inf, 'seg', zeros(0, 5), 'sweep', [], 'stop', '', 'W', NaN, ...
        'k_entry', NaN, 'k_hor', Inf, 'turn_d', Inf, 'turned', false, 'out_seen', false, 'result', '', ...
        'L', NaN, 't_viol', NaN, 'L_lin', NaN, 'turn_t', Inf, 'turn_yaw', false, 'yaw_turn', [], 'f8', [], 'f8_yaw', [], 'rh_hold', [], 'rh_last', Inf);   % turn_t: stage RT,
                                    % turn at this time [s]; turn_yaw / yaw_turn: stage YR, the turn also yaws the nose by 180 deg;
                                    % f8 / rh_hold: stage M8, figure-eight re-learning [t8, T8, s_c, A, n] and the window
                                    % [t_a, t_b] in which no rehearsal starts; rh_last: stage NM, no rehearsal starts after it
end
if C.lin.on
    S.lin = struct('on', false);
end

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
    if C.mis.on
        wm = C.wbar;
        if ~isempty(C.wd)
            wm = mean(C.wd, 2);
        end
        va = norm(opt.mission.v*[cos(C.wb.course); sin(C.wb.course)] - wm);
        out = struct('seed', seed, 'mode', mode, 't_loss', t_loss, 't_det', k_det*dt, 'airspeed', va, ...
            'infeasible', va > opt.mission.va_max);
        out.params = struct('u_drag', u_drag, 'wbar', C.wbar, 'w_mean', wm, 'sigma_u', C.sig, 'psi0', C.psi0, ...
            'kd_true', C.env.kd_true, 'gust_sigma', em.gust_sigma, 'gust_tau', em.gust_tau, ...
            'truth_D1', tm.drag.D1, 'truth_D2', tm.drag.D2, 'm_truth', tm.m);   % ENV-F / DR: logged
        if C.vr
            out.params.vr_vehicle = C.vr_iv;   % stage V1: the real vehicle whose vibration is replayed
        end
        if isfield(C, 'wsrc')
            out.params.wind_source = C.wsrc;
        end
        if ~out.infeasible
            out.mis = mission_run(S, C, opt.mission);
        end
        return;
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
kd_on = false;
for k = S.k + 1:k_end
    t0 = (k - 1)*dt;
    t1 = k*dt;
    if C.kd_release && ~kd_on && k > C.k_det
        o.keep(C.kd_ix) = 1;        % stage E3 (E0-kd): drag scale estimated from detection on
        kd_on = true;
    end
    if C.kd_hold && ~kd_on && k > C.k_det
        o.keep(C.kd_ix) = 0;        % stage ENV-E (kdhold): drag scale a consider state from detection on
        kd_on = true;
    end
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
        if C.mis.on && t0 >= S.mis.t_sw
            ref = mis_ref(t0, S.mis, C);
        elseif C.mis.on && ~isempty(S.mis.sweep) && t0 >= S.mis.sweep(1) && t0 < S.mis.sweep(2)
            % stage R0: post-detection sweeps on the straight path (no reference switch)
            [ref(7), ref(8)] = yaw_ref(t0 - S.mis.sweep(1), C);
        end
    end
    xh = S.x;
    if C.main_mix
        % stage ENV-G: the controller flies on the khgm mixture mean (weights: running GNSS-phase
        % likelihood up to detection, frozen after; ENV_MIX_MEAN)
        xh = env_mix_mean(S, C, k);
    end
    if C.main_bank > 0
        xh = S.bank(C.main_bank).x;  % stage G3: E1g flies the vehicle
        Em = S.bank(C.main_bank).e1;
        if ~isempty(Em) && isfield(Em.g, 'reh_cl') && Em.g.reh_cl && ~isempty(Em.rh)
            xh = Em.rh(1).x{1};     % stage NM, E1hdc: a rehearsal is flown closed loop on its first clone (no GNSS)
        end
    end
    if C.lin.on && C.lin.ctrl && S.lin.on
        xh = lin_full(S, C, t0);    % stage A1e: the linear filter feeds the controller
    end
    if C.env.truth_ctrl
        % stage ENV: open-loop evaluation, the controller flies on the truth (all estimators passive)
        xh(1:7) = S.xt(1:7);
        xh(13:14) = C.wbar + S.wg;
        xh(15:16) = 0;
        xh(22:23) = C.env.kd_true;
    end
    emc = em;
    if C.main_bank > 0 && ~isempty(S.bank(C.main_bank).e1)
        emc = S.bank(C.main_bank).e1.em;   % stage DR: E1g flies on its own (calibrated) drag model
    end
    emc.drag.D2 = emc.drag.D2*diag(xh(22:23));
    emc.drag.D1 = emc.drag.D1*diag(xh(22:23));   % stage G3b: the drag scale also scales a linear term (E0: D1 = 0)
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
        if ~isfinite(S.diverged)
            S.diverged = t0;        % keep the first time: a later branch of a diverged trunk stops at once
        end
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
    if C.mis.on && k == C.k_loss
        S.mis.s_e = S.xt(1);        % zone entry edge: the true along-track position at t_loss
    end
    dT = C.dT_end*min(max((t1 - C.t_loss)/C.duration, 0), 1);
    [sg, sa] = imu_sigma(f_body, C);
    na = sa*C.Nacc(:, k);
    if C.vr
        na = na + C.vrH(:, 1 + mod(C.vr_off + k - 1, size(C.vrH, 2)));   % stage V1: replayed real vibration
    end
    [gyro, acc] = p2d_imu(w_cmd, f_body, ie, dT, sg*C.Ngyro(:, k), na);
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
    if C.gv
        S.zv = [NaN; NaN];
    end
    if mod(k, ge) == 0 && (k < C.k_loss || (C.mis.on && S.xt(1) < S.mis.s_e))
        zg = S.xt(1:2) + S.beta + C.s_gnss*C.Ngnss(:, k);
        if C.gv
            S.zv = S.xt(3:4) + C.s_gv*C.Ngv(:, k);   % stage G1: GNSS velocity, NED (not fused; E1g / E2 use it)
        end
    end
    if C.mis.on && C.mis.relearn && mod(k, ge) == 0 && k > C.k_loss
        % stage MR: the vehicle sees its GNSS come back (a fix after the outage) or go again (a fix missing)
        if ~isempty(zg) && isfinite(S.kl)
            S.klp = S.kl;
            S.kreg = k;
            S.kl = Inf;
        elseif isempty(zg) && ~isfinite(S.kl)
            S.kl = k;
        end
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
    if C.lin.on
        S = lin_step(S, C, k, gyro, acc, zg);
    end
    for ib = 1:numel(C.bank)
        if S.bank(ib).out
            continue;               % beyond e_stop: no longer flown
        end
        if C.bank(ib).same && k <= C.k_det
            % equal to E0 up to detection (same model, constants and data): copied, not re-run
            if k == C.k_det
                S.bank(ib).x = S.x;
                S.bank(ib).P = S.P;
            end
            continue;
        end
        if C.bank(ib).mix
            continue;               % ENV1c: kdgm is the mixture of its components (ENV_MIX), not flown
        end
        ob = C.bank(ib).o;
        if C.bank(ib).e1
            if C.mis.on && C.mis.relearn && k == S.kreg && ~isempty(zg) && isfield(S.bank(ib).e1.g, 'reh_on') && ...
                    S.bank(ib).e1.g.reh_on
                % stage MR: the real outage just ended; its drift (estimate before this fix minus the fix, plus the
                % correction applied during it) is kept as a test of the learned drift (REH_DRIFT)
                Er = S.bank(ib).e1;
                rr = struct('tau', (k - S.klp)*dt, 't_start', S.klp*dt, 'v', S.bank(ib).x(1:2) - zg + Er.cum, 'c', Er.rc);
                if isempty(Er.real)
                    Er.real = rr;
                else
                    Er.real(end + 1) = rr;
                end
                Er.cum = [0; 0];
                S.bank(ib).e1 = Er;
            end
            % stage E1a: E1g (requirement 5 before the step, block 2 after it; drag scale as kdall)
            [S.bank(ib).e1, obR, blkR] = e1g_pre(S.bank(ib).e1, acc);
            if isfield(S.bank(ib).e1.g, 'oracle') && S.bank(ib).e1.g.oracle.noise
                % stage OH, ORACLE (headroom measurement only): the accelerometer noise excess from the truth
                % per-sample std of this step instead of the filter's own estimate
                obR.Ram(1:2, 1:2) = S.bank(ib).e1.oc.Ram(1:2, 1:2) + max(sa^2 - S.bank(ib).e1.g.s_nom2, 0)*eye(2);
            end
            if C.bank(ib).gm
                % stage G3b: khgm+ component, its log-likelihood summed up to detection (as khgm)
                [S.bank(ib).x, S.bank(ib).P, ~, ~, ll] = env_ekf_step_nis(S.bank(ib).x, S.bank(ib).P, gyro, ...
                    acc, mag, zg, S.bank(ib).e1.em, obR);
                if k <= C.k_det
                    S.bank(ib).ll = S.bank(ib).ll + ll;
                end
            elseif isfield(S.bank(ib).e1.g, 'noise_est') && strcmp(S.bank(ib).e1.g.noise_est, 'blkf')
                % stage V3: E1k, the accelerometer fused at the block rate (E1K_EKF_STEP)
                [S.bank(ib).x, S.bank(ib).P] = e1k_ekf_step(S.bank(ib).x, S.bank(ib).P, gyro, acc, mag, zg, ...
                    S.bank(ib).e1.em, obR, blkR);
            elseif C.bank(ib).ak
                % stage G3e: E0 with a published noise-adaptive block (IAE / VB-AKF, AKF_EKF_STEP)
                [S.bank(ib).x, S.bank(ib).P, S.bank(ib).ak] = akf_ekf_step(S.bank(ib).x, S.bank(ib).P, gyro, acc, ...
                    mag, zg, S.bank(ib).e1.em, obR, S.bank(ib).ak);
                if ib == C.main_bank && k == C.k_loss
                    S.env.akf = akf_snap(S.bank(ib).ak);
                elseif ib == C.main_bank && k == C.k_loss + round(60/dt)
                    S.env.akf60 = akf_snap(S.bank(ib).ak);
                end
            elseif isfield(S.bank(ib).e1.g, 'dbg_log') && S.bank(ib).e1.g.dbg_log && ib == C.main_bank
                % diagnosis only (KS anomaly): the wind-state increments of the prediction, the accelerometer update and
                % the GNSS update, summed per second (S.env.dbg_inc rows: pred, acc, gnss x [mean(2); gust(2)])
                x0 = S.bank(ib).x(13:16);
                [S.bank(ib).x, S.bank(ib).P, ~, dg, trc] = wps_ekf_step_aug(S.bank(ib).x, S.bank(ib).P, gyro, acc, mag, ...
                    zg, S.bank(ib).e1.em, obR);
                inc = [dg(1:4) - x0; dg(5:8) - dg(1:4); dg(9:12) - dg(5:8)];
                % stage DX2 rev. 2: the position moved by the accelerometer / magnetometer update and by the GNSS
                % update, summed every step (S.env.dbgU, logged as the last 2 x 2 rows of S.env.dbg)
                if ~isfield(S.env, 'dbgU')
                    S.env.dbgU = zeros(4, 1);
                end
                S.env.dbgU = S.env.dbgU + [dg(15:16) - dg(13:14); dg(17:18) - dg(15:16)];
                % stage DG trace (DG_criteria.md): per second, the summed accelerometer NIS and step count, and the
                % summed velocity / wind increments of the accelerometer update, whole and through the consider channel
                if ~isfield(S.env, 'dbg_tr')
                    S.env.dbg_tr = zeros(15, 0);
                end
                jt = floor(k*dt);
                if isempty(S.env.dbg_tr) || S.env.dbg_tr(1, end) ~= jt
                    S.env.dbg_tr(:, end + 1) = [jt; zeros(14, 1)];
                end
                if all(isfinite(trc))
                    S.env.dbg_tr(2:15, end) = S.env.dbg_tr(2:15, end) + [trc; 1];
                end
                if ~isfield(S.env, 'dbg_inc')
                    S.env.dbg_inc = zeros(13, 0);
                end
                js = floor(k*dt);
                if isempty(S.env.dbg_inc) || S.env.dbg_inc(1, end) ~= js
                    S.env.dbg_inc(:, end + 1) = [js; zeros(12, 1)];
                end
                S.env.dbg_inc(2:13, end) = S.env.dbg_inc(2:13, end) + inc;
            else
                [S.bank(ib).x, S.bank(ib).P] = wps_ekf_step_aug(S.bank(ib).x, S.bank(ib).P, gyro, acc, mag, zg, ...
                    S.bank(ib).e1.em, obR);
            end
            S.bank(ib).e1 = e1g_post(S.bank(ib).e1, S.bank(ib).x, acc, S.zv, k, S.kl, ge, dt, ...
                C.bank(ib).em.gust_tau);
            if k < C.k_loss && isfield(S.bank(ib).e1.g, 'oracle') && isfield(S.bank(ib).e1.g.oracle, 'gust') && ...
                    S.bank(ib).e1.g.oracle.gust
                % stage CE3, ORACLE (headroom measurement only): the truth wind series at the fixes of the gust window,
                % and at each of E1h's gust-model updates the model fitted to it instead
                Eo = S.bank(ib).e1;
                if mod(k, ge) == 0 && k*dt >= Eo.g.t0
                    Eo.Wt(:, end + 1) = C.wbar + S.wg;
                    Eo.Wtt(end + 1) = k*dt;
                end
                if Eo.tu == k*dt
                    [sgo, Tgo] = oracle_gust_fit(Eo.Wtt, Eo.Wt, Eo.g);
                    if isfinite(sgo) && isfinite(Tgo)
                        Eo.s = sgo;
                        Eo.Tg = Tgo;
                        Eo = reh_gust(Eo, max(sgo, Eo.g.sig_floor), Tgo, dt);
                    end
                end
                S.bank(ib).e1 = Eo;
            end
            if ib == C.main_bank && k == S.kl && isfield(S.bank(ib).e1, 'e2_law') && ~isempty(S.bank(ib).e1.e2_law)
                S.env.e2obs = struct('t', S.bank(ib).e1.e2_t, 'W', S.bank(ib).e1.e2_W, 'Va', S.bank(ib).e1.e2_Va);   % stage WL
                                    % (logging only): the samples the law was fitted on, and the air velocity behind them
                S.env.e2law = S.bank(ib).e1.e2_law;   % PLAN_v5 S3: E2's wind law at the start of each outage (the
                                    % final pass keeps the one at its own loss)
            end
            if ib == C.main_bank && k == C.k_loss
                S.env.e1w = [S.bank(ib).e1.s; S.bank(ib).e1.em.gust_tau];   % stage O2: gust model at the loss
                S.env.dn0 = S.bank(ib).e1.dn;   % stage V12: the member's accelerometer noise estimate at the loss
                S.env.ram0 = diag(obR.Ram(1:2, 1:2));   % stage SC: the accelerometer R the member used at the loss
                                    % (E1h: nominal + its noise excess; IAE / VB: their nominal, adapted values in env.akf)
                S.env.gust0 = [S.bank(ib).e1.oc.Qd(15, 15); S.bank(ib).e1.em.gust_tau];   % stage SC: its gust model at
                                    % the loss (process-noise variance per step, time constant)
                S.env.ewl = S.bank(ib).x(13:14) + S.bank(ib).x(15:16) - (C.wbar + S.wg);   % stage OH: the member's
                                    % wind error at the loss (truth for logging only), before any oracle
                S.env.em0 = [diag(S.bank(ib).e1.em.drag.D1); diag(S.bank(ib).e1.em.drag.D2)]/S.bank(ib).e1.em.m;   % stage OH:
                                    % the member's drag model per unit mass at the loss (check of the drag oracle)
                S.env.vt0 = rot2d(S.xt(7)).'*(S.xt(3:4) - C.wbar - S.wg);   % stage O4: truth air velocity (body)
                                    % at the loss, for the calibration error (logging only; no filter reads it)
            end
            if S.bank(ib).e1.cal_new
                % stage DR: apply the drag calibration once (E1G_DRAGFIT): E1g's drag model becomes the
                % calibrated form (per unit mass x its mass), the drag-scale consider states restart at 1
                % with the calibration's relative uncertainty, and the gust statistic uses that form
                S.bank(ib).e1.cal_new = false;
                cl = S.bank(ib).e1.cal;
                S.env.e1cal = cl;
                if cl.ok
                    me = S.bank(ib).e1.em;
                    if cl.form == 'Q'
                        me.drag.D1 = zeros(2);
                        me.drag.D2 = diag(cl.c*me.m);
                    elseif cl.form == 'M'
                        me.drag.D1 = diag(cl.c(:, 1)*me.m);   % stage O4: mixed form (PX4 MCOEF + BCOEF)
                        me.drag.D2 = diag(cl.c(:, 2)*me.m);
                    else
                        me.drag.D1 = diag(cl.c*me.m);
                        me.drag.D2 = zeros(2);
                    end
                    S.bank(ib).e1.em = me;
                    S.bank(ib).e1.g.D1 = me.drag.D1;
                    S.bank(ib).e1.g.D2 = me.drag.D2;
                    ix = C.kd_ix_env;
                    S.bank(ib).x(ix) = 1;
                    S.bank(ib).P(ix, :) = 0;
                    S.bank(ib).P(:, ix) = 0;
                    S.bank(ib).P(ix, ix) = diag(cl.sig_rel.^2);
                    gE = S.bank(ib).e1.g;
                    if isfield(gE, 'kd_learn') && gE.kd_learn
                        % stage G3d, kdall as published: from the prior on, the drag scale is a free state
                        S.bank(ib).P(ix, ix) = gE.kd_sig0^2*eye(numel(ix));
                        S.bank(ib).e1.oc.keep(ix) = 1;
                    end
                    if isfield(gE, 'cal_bias_reinit') && gE.cal_bias_reinit && isfield(cl, 'sig_b') && all(isfinite(cl.b(:))) && ...
                            all(isfinite(cl.sig_b(:)))
                        % stage BR (analysis/staged/env/BR_criteria.md): the accelerometer bias state restarts from the
                        % calibration's own offset (its fit models drag AND offset on the same data, KC.md); its variance is
                        % the fit's two-half spread floored at its own least-squares standard error (E1G_DRAGFIT_SM);
                        % uncorrelated with the rest (the old estimate had absorbed the nominal drag's misfit)
                        sb2 = cl.sig_b(:).^2;   % review: the old variance was itself over-confident
                        S.bank(ib).x(8:9) = cl.b(:);
                        S.bank(ib).P(8:9, :) = 0;
                        S.bank(ib).P(:, 8:9) = 0;
                        S.bank(ib).P(8:9, 8:9) = diag(sb2);
                    end
                    if isfield(gE, 'dbg_bias_truth') && gE.dbg_bias_truth
                        % diagnosis only (KS anomaly, ORACLE, never in a judged run): the accelerometer bias state
                        % set to the truth's effective bias at the calibration, tight, uncorrelated
                        S.bank(ib).x(8:9) = ie.ba0(1:2) + ie.ca(1:2)*dT + S.bam + ie.Sa(1:2, 3)*f_body(3);
                        S.bank(ib).P(8:9, :) = 0;
                        S.bank(ib).P(:, 8:9) = 0;
                        S.bank(ib).P(8:9, 8:9) = 1e-4*eye(2);
                    end
                end
                if isfield(S.bank(ib).e1.g, 'oracle') && S.bank(ib).e1.g.oracle.drag
                    % stage OH, ORACLE (headroom measurement only): the truth drag law per unit mass, at the
                    % estimator's mass, replaces the calibration; drag scale 1 with the floor uncertainty
                    me = S.bank(ib).e1.em;
                    me.drag.d0 = C.tm.drag.d0(1:2)*me.m/C.tm.m;
                    me.drag.D1 = C.tm.drag.D1(1:2, 1:2)*me.m/C.tm.m;
                    me.drag.D2 = C.tm.drag.D2(1:2, 1:2)*me.m/C.tm.m;
                    S.bank(ib).e1.em = me;
                    S.bank(ib).e1.g.D1 = me.drag.D1;
                    S.bank(ib).e1.g.D2 = me.drag.D2;
                    ix = C.kd_ix_env;
                    S.bank(ib).x(ix) = 1;
                    S.bank(ib).P(ix, :) = 0;
                    S.bank(ib).P(:, ix) = 0;
                    S.bank(ib).P(ix, ix) = S.bank(ib).e1.g.sig_floor_rel^2*eye(numel(ix));
                    if isfield(S.bank(ib).e1.g, 'cal_sig_set') && isfinite(S.bank(ib).e1.g.cal_sig_set)
                        % stage DG (DG_criteria.md; diagnosis): the truth drag with a set claimed uncertainty
                        S.bank(ib).P(ix, ix) = S.bank(ib).e1.g.cal_sig_set^2*eye(numel(ix));
                    end
                end
            end
            if isfield(S.bank(ib).e1.g, 'reh_on') && S.bank(ib).e1.g.reh_on
                % stage RH: rehearsed outages (clones without GNSS) up to the loss; at the loss the gust model of
                % the best-scoring candidate (completed rehearsals only) is applied from then on
                hold = C.mis.on && ~isempty(S.mis.rh_hold) && k*dt >= S.mis.rh_hold(1) && k*dt < S.mis.rh_hold(2);
                                    % stage M8: no rehearsal starts during the figure-eight re-learning (its plan)
                if isfield(S.bank(ib).e1.g, 'reh_post') && S.bank(ib).e1.g.reh_post && k < C.k_loss
                    hold = true;    % stage NM: no rehearsal before the first loss (normal mission)
                end
                if C.mis.on && k*dt > S.mis.rh_last
                    hold = true;    % stage NM: a rehearsal must end before the planned crossing of the learned edge
                end
                S.bank(ib).e1 = reh_step(S.bank(ib).e1, S.bank(ib).x, S.bank(ib).P, C.bank(ib).em, gyro, acc, ...
                    mag, zg, k, S.kl, dt, ge, hold);
                if k == S.kl
                    S.bank(ib).e1.psi_loss = S.bank(ib).x(7);   % stage MR: the heading the learned drift belongs to
                    [S.bank(ib).e1, rlog] = reh_choose(S.bank(ib).e1, C.bank(ib).em, dt);
                    if ib == C.main_bank
                        S.env.reh = rlog;
                    end
                end
                if k > S.kl
                    % stage RD: the learned drift curve removed from the position estimate (zero unless E1hd): its
                    % rate on the segment of the rehearsal checkpoints the time since the loss falls in (the last
                    % segment's rate after the last checkpoint)
                    % stage MR: off once the heading has moved more than reh_psi_tol from the loss (a turn or the nose-
                    % turned return: the drift learned on the old heading no longer applies); the position covariance
                    % grows with the rehearsals' spread about the learned curve (vq)
                    Ec = S.bank(ib).e1;
                    if isfinite(Ec.psi_loss) && abs(wrap_pi(S.bank(ib).x(7) - Ec.psi_loss)) <= Ec.g.reh_psi_tol
                        ch = Ec.g.reh_chk;
                        sg = min(find((k - S.kl)*dt <= ch, 1), numel(ch));
                        if isempty(sg)
                            sg = numel(ch);
                        end
                        dx = Ec.vd(:, sg)*dt;
                        S.bank(ib).x(1:2) = S.bank(ib).x(1:2) - dx;
                        S.bank(ib).P(1:2, 1:2) = S.bank(ib).P(1:2, 1:2) + max(Ec.vq(sg), 0)*dt*eye(2);
                        Ec.cum = Ec.cum + dx;
                        S.bank(ib).e1 = Ec;
                    end
                end
            end
            if isfield(S.bank(ib).e1.g, 'ls_on') && S.bank(ib).e1.g.ls_on
                % stage V3, E2 v3's loss smoothing (no truth): keep its own wind estimates at the fixes while GNSS is
                % there; at the first missing fix of an outage, replace the wind by their mean (see the member's setup)
                El = S.bank(ib).e1;
                if ~isfield(El, 'lsw')
                    El.lsw = zeros(2, 0);
                end
                gps_on = k < C.k_loss || ~isfinite(S.kl);
                if gps_on && mod(k, ge) == 0
                    El.lsw(:, end + 1) = S.bank(ib).x(13:14) + S.bank(ib).x(15:16);
                    nk = max(1, round(El.g.ls_T/(ge*dt)));
                    if size(El.lsw, 2) > nk
                        El.lsw = El.lsw(:, end - nk + 1:end);
                    end
                end
                if k == S.kl && size(El.lsw, 2) >= 2
                    wm = mean(El.lsw, 2);
                    vw = var(El.lsw, 0, 2);
                    w0 = S.bank(ib).x(13:14) + S.bank(ib).x(15:16);   % its wind estimate before the smoothing
                    S.bank(ib).x(13:14) = wm;
                    S.bank(ib).x(15:16) = 0;
                    S.bank(ib).P(15:16, :) = 0;
                    S.bank(ib).P(:, 15:16) = 0;
                    sgw = max(El.s, El.g.sig_floor);
                    if ~isfinite(sgw)
                        sgw = C.bank(ib).em.gust_sigma;
                    end
                    S.bank(ib).P(15:16, 15:16) = sgw^2*eye(2);
                    S.bank(ib).P(13:14, 13:14) = S.bank(ib).P(13:14, 13:14) + diag(vw);
                    El.lsw = zeros(2, 0);
                    if ib == C.main_bank
                        S.env.ls_n(end + 1) = k*dt;   % stage V3 (logging only): when the smoothing acted
                        S.env.ls_dw(:, end + 1) = wm - w0;   % stage V3 (logging only): the shift of its wind estimate
                    end
                end
                S.bank(ib).e1 = El;
            end
            ofin = isfield(S.bank(ib).e1.g, 'oracle') && isfield(S.bank(ib).e1.g.oracle, 'final') && ...
                S.bank(ib).e1.g.oracle.final;   % stage OB: the oracle acts at the final pass's loss (a later outage)
            if ((~ofin && k == C.k_loss) || (ofin && k == S.kl && k > C.k_loss)) && ...
                    isfield(S.bank(ib).e1.g, 'oracle') && S.bank(ib).e1.g.oracle.wind
                % stage OH, ORACLE (headroom measurement only): the member's wind at the loss set to the best
                % predictor of the coming wind, the truth's 10 s low-pass (LOSS_RESET 'wind_mean'), gust state 0
                % (revised after the pilot: the instantaneous truth includes turbulence that changes at once)
                Tw = loss_reset(struct('x', S.bank(ib).x, 'wg', S.wg, 'k', k), C, 'wind_mean');
                S.bank(ib).x(13:14) = Tw.x(13:14);
                S.bank(ib).x(15:16) = 0;
                % stage OHR: the covariance the oracle implies (revised after the OH pilot, where the old
                % wind-velocity cross-covariances pulled the wind back at once): no correlation of the wind
                % states with the others; the mean wind known (variance floor); the gust state at the
                % stationary variance of the member's own (measured) gust model
                iw = 13:16;
                S.bank(ib).P(iw, :) = 0;
                S.bank(ib).P(:, iw) = 0;
                sgw = max(S.bank(ib).e1.s, S.bank(ib).e1.g.sig_floor);
                if ~isfinite(sgw)
                    sgw = C.bank(ib).em.gust_sigma;
                end
                S.bank(ib).P(iw, iw) = diag([S.bank(ib).e1.g.oracle_p0*[1 1], sgw^2*[1 1]]);
                if S.bank(ib).e1.g.oracle.bias
                    % stage OHR (revised after its pilot): the accelerometer bias and the tilt set to the truth
                    % too (LOSS_RESET 'tilt_ba'). On a straight leg a wind error is compensated by a bias error
                    % (both give a constant body force), so the wind alone cannot be set right
                    Tb = loss_reset(struct('x', S.bank(ib).x, 'xt', S.xt, 'k', k, 'bam', S.bam, 'fb', S.fb), ...
                        C, 'tilt_ba');
                    ibt = [5 6 8 9];
                    S.bank(ib).x(ibt) = Tb.x(ibt);
                    S.bank(ib).P(ibt, :) = 0;
                    S.bank(ib).P(:, ibt) = 0;
                    S.bank(ib).P(ibt, ibt) = diag([S.bank(ib).e1.g.oracle_pt*[1 1], S.bank(ib).e1.g.oracle_pb*[1 1]]);
                end
                if ib == C.main_bank
                    S.env.ewl_or = S.bank(ib).x(13:14) + S.bank(ib).x(15:16) - (C.wbar + S.wg);   % after the oracle
                end
            end
            if ofin && S.bank(ib).e1.g.oracle.wfull && isfinite(S.kl) && S.kl > C.k_loss && k >= S.kl
                % stage OB, O-full (bound only): through the final pass's outage the filter's wind is the truth wind
                % (mean slot = truth, gust slot 0), with no correlation to the other states and the known-wind floor
                iw = 13:16;
                S.bank(ib).x(13:14) = C.wbar + S.wg;
                S.bank(ib).x(15:16) = 0;
                S.bank(ib).P(iw, :) = 0;
                S.bank(ib).P(:, iw) = 0;
                S.bank(ib).P(iw, iw) = S.bank(ib).e1.g.oracle_p0*eye(4);
            end
            if ofin && ib == C.main_bank && isfinite(S.kl) && S.kl > C.k_loss && k >= S.kl
                % stage OB (logging only): the member's wind error through the final pass's outage, after the oracle
                ew = norm(S.bank(ib).x(13:14) + S.bank(ib).x(15:16) - (C.wbar + S.wg));
                if k == S.kl
                    S.env.ewf0 = ew;
                end
                S.env.ewfmax = max([S.env.ewfmax, ew]);
            end
            continue;
        end
        if C.bank(ib).gm
            % stage ENV1c: gust-model component (drag scale estimated over the whole flight); its
            % innovation log-likelihood is summed up to detection for the kdgm weights
            [S.bank(ib).x, S.bank(ib).P, ~, ~, ll] = env_ekf_step_nis(S.bank(ib).x, S.bank(ib).P, gyro, ...
                acc, mag, zg, C.bank(ib).em, ob);
            if k <= C.k_det
                S.bank(ib).ll = S.bank(ib).ll + ll;
            end
            continue;
        end
        if k > C.k_det && strcmp(C.bank(ib).post, 'ins')
            % A0: strapdown INS from detection on (ENV_INS_STEP)
            [S.bank(ib).x, S.bank(ib).P] = env_ins_step(S.bank(ib).x, S.bank(ib).P, gyro, acc, mag, zg, ...
                C.bank(ib).em, ob);
            continue;
        end
        if k > C.k_det
            ob = env_post(ob, C.bank(ib).post, C, (k - C.k_det)*dt, S.bank(ib).gate);
        end
        if strcmp(C.bank(ib).post, 'kdnis')
            % stage ENV1b: flown from the start (the step equals E0's, drag scale held) to track the
            % accelerometer NIS EMA; its value at detection is the reference; from detection on the drag
            % scale is updated only while the EMA exceeds nis_ratio x the reference
            [S.bank(ib).x, S.bank(ib).P, ~, nis_a] = env_ekf_step_nis(S.bank(ib).x, S.bank(ib).P, gyro, acc, ...
                mag, zg, C.bank(ib).em, ob);
            S.bank(ib).nis = C.env.a_nis*S.bank(ib).nis + (1 - C.env.a_nis)*nis_a;
            if k == C.k_det
                S.bank(ib).nis_ref = S.bank(ib).nis;
            end
            if k >= C.k_det
                S.bank(ib).gate = S.bank(ib).nis > C.env.kdvar.nis_ratio*S.bank(ib).nis_ref;
            end
            continue;
        end
        if C.bank(ib).nn
            % stage ENV0b: hybrid drag model (physical term + learned residual, ENV_EKF_STEP_NN)
            [S.bank(ib).x, S.bank(ib).P] = env_ekf_step_nn(S.bank(ib).x, S.bank(ib).P, gyro, acc, mag, zg, ...
                C.bank(ib).em, ob);
        else
            [S.bank(ib).x, S.bank(ib).P] = wps_ekf_step_aug(S.bank(ib).x, S.bank(ib).P, gyro, acc, mag, zg, ...
                C.bank(ib).em, ob);
        end
        if k > C.k_det && strcmp(C.bank(ib).post, 'kdbnd')
            % stage ENV1b: drag scale projected onto [lo, hi] after each update
            S.bank(ib).x(C.kd_ix_env) = min(max(S.bank(ib).x(C.kd_ix_env), C.env.kdvar.bound(1)), ...
                C.env.kdvar.bound(2));
        end
    end
    if C.env.on
        if k >= C.k_loss
            % truth heading and the largest truth yaw rate after the loss (checks K5 / K6)
            S.env.rate_max = max(S.env.rate_max, abs(wrap_pi(S.xt(7) - S.env.psi_prev))/dt);
            % stage ENV-H: split of the main filter's position error after the loss (truth used for
            % logging only): Ia = int (air-velocity error), Iw = int (wind error), Iwt = int (true wind
            % change since the loss); ep0 / ew0 / wt0 = position error, wind error, true wind at the loss
            wt = C.wbar + S.wg;
            wh = S.x(13:14) + S.x(15:16);
            if k == C.k_loss
                S.env.ep0 = S.x(1:2) - S.xt(1:2);
                S.env.ew0 = wh - wt;
                S.env.wt0 = wt;
            else
                S.env.Ia = S.env.Ia + ((S.x(3:4) - wh) - (S.xt(3:4) - wt))*dt;
                S.env.Iw = S.env.Iw + (wh - wt)*dt;
                S.env.Iwt = S.env.Iwt + (wt - S.env.wt0)*dt;
            end
            if C.main_bank > 0 && isfield(S.bank(C.main_bank).e1, 'g') && isfield(S.bank(C.main_bank).e1.g, 'dbg_log') && ...
                    S.bank(C.main_bank).e1.g.dbg_log
                % diagnosis only (stage DX2 rev. 1): the same split for the flying member, integrated every step
                % (1 Hz samples alias the gust response); logged as the last 4 rows of S.env.dbg
                if ~isfield(S.env, 'dbgI')
                    S.env.dbgI = zeros(4, 1);
                end
                xm = S.bank(C.main_bank).x;
                whm = xm(13:14) + xm(15:16);
                S.env.dbgI = S.env.dbgI + [(xm(3:4) - whm) - (S.xt(3:4) - wt); whm - wt]*dt;
            end
        end
        S.env.psi_prev = S.xt(7);
        if C.env.tr_every > 0 && k < C.k_loss && mod(k, C.env.tr_every) == 0
            % stage ENV0b training sample (GNSS phase): E0's air velocity and the accelerometer residual
            % of the physical drag model; truth columns for evaluation only (never used by a filter)
            S.env.tr(:, end + 1) = env_train_sample(S, C, acc, k);
        end
        if C.env.mix && k == C.k_det
            % stage ENV1c: kdgm weights frozen at detection (summed log-likelihoods of the GNSS phase)
            ig = find([C.bank.gm]);
            S.env.llgm = [S.bank(ig).ll].';
            S.env.wgm = exp(S.env.llgm - max(S.env.llgm));
            S.env.wgm = S.env.wgm/sum(S.env.wgm);
        end
        if k == C.k_loss
            S.env.p0 = S.xt(1:2);
        elseif k > C.k_loss && mod(k - C.k_loss, C.n_log) == 0
            if C.env.mix
                S = env_mix(S, C, k);
            end
            nb1 = numel(C.bank) + 1;
            eb = zeros(nb1, 1);
            ev = NaN(2*nb1, 1);
            Pl = NaN(3*nb1, 1);
            eb(1) = norm(S.x(1:2) - S.xt(1:2));
            ev(1:2) = S.x(1:2) - S.xt(1:2);
            Pl(1:3) = [S.P(1, 1); S.P(1, 2); S.P(2, 2)];
            for ib = 1:numel(C.bank)
                xb = S.bank(ib).x;
                Pb = S.bank(ib).P;
                if C.bank(ib).same && k < C.k_det
                    xb = S.x;
                    Pb = S.P;
                end
                eb(ib + 1) = norm(xb(1:2) - S.xt(1:2));
                if S.bank(ib).out
                    eb(ib + 1) = NaN;
                else
                    ev(2*ib + (1:2)) = xb(1:2) - S.xt(1:2);   % ENV1c: error vector and position covariance
                    Pl(3*ib + (1:3)) = [Pb(1, 1); Pb(1, 2); Pb(2, 2)];
                    if eb(ib + 1) > C.env.e_stop && ~(C.env.mix && C.bank(ib).gm) && ib ~= C.main_bank
                        S.bank(ib).out = true;   % last logged value is the first beyond e_stop
                    end
                end
            end
            S.env.ev(:, end + 1) = ev;
            S.env.Pp(:, end + 1) = Pl;
            if C.main_bank > 0 && isfield(S.bank(C.main_bank).e1, 'g') && isfield(S.bank(C.main_bank).e1.g, 'dbg_log') && ...
                    S.bank(C.main_bank).e1.g.dbg_log
                % diagnosis only (KS anomaly): the flying member's p, v, b_a, wind mean + gust, drag scale, e_a, their
                % covariance block, and the truth (p, v, wind, effective accelerometer bias)
                idg = [1:4, 8:9, 13:16, 22:25];
                xb = S.bank(C.main_bank).x;
                Pb = S.bank(C.main_bank).P;
                bat = ie.ba0(1:2) + ie.ca(1:2)*dT + S.bam + ie.Sa(1:2, 3)*f_body(3);
                if ~isfield(S.env, 'dbg')
                    S.env.dbg = zeros(1 + numel(idg) + numel(idg)^2 + 16, 0);
                end
                if ~isfield(S.env, 'dbgI')
                    S.env.dbgI = zeros(4, 1);
                end
                if ~isfield(S.env, 'dbgU')
                    S.env.dbgU = zeros(4, 1);
                end
                S.env.dbg(:, end + 1) = [k*dt - C.t_loss; xb(idg); reshape(Pb(idg, idg), [], 1); S.xt(1:4); C.wbar + S.wg; bat; ...
                    S.env.dbgI; S.env.dbgU];   % rows end-7:end-4: per-step integrals since t_loss, air-velocity error (2),
                                               % wind error (2); last 4 rows: position moved by the acc/mag update (2), GNSS (2)
            end
            S.env.sw(:, end + 1) = [S.env.Ia; S.env.Iw; S.env.Iwt; S.x(13:14) + S.x(15:16) - C.wbar - S.wg; ...
                S.x(1:2) - S.xt(1:2)];   % stage ENV-H (10 rows)
            S.env.out = eb(1) > C.env.e_stop && all(isnan(eb(2:end)) | eb(2:end) > C.env.e_stop);
            S.env.t(end + 1) = k*dt - C.t_loss;
            S.env.d(end + 1) = norm(S.xt(1:2) - S.env.p0);
            S.env.pt(:, end + 1) = S.xt(1:2);   % true position (logging only; distances from the final entry)
            S.env.e(:, end + 1) = eb;
            S.env.psi(end + 1) = S.xt(7);
            kdl = S.x(C.kd_ix_env);             % drag scales, E0 then the bank (stage ENV1b log)
            for ib = 1:numel(C.bank)
                xb = S.bank(ib).x;
                if C.bank(ib).same && k < C.k_det
                    xb = S.x;
                end
                kdl = [kdl; xb(C.kd_ix_env)]; %#ok<AGROW>
            end
            S.env.kd(:, end + 1) = kdl;
            gl = false(numel(C.bank), 1);       % kdnis: drag scale released at this sample
            for ib = 1:numel(C.bank)
                gl(ib) = S.bank(ib).gate;
            end
            S.env.gate(:, end + 1) = gl;
            nl = zeros(numel(C.bank), 1);
            for ib = 1:numel(C.bank)
                nl(ib) = S.bank(ib).nis/S.bank(ib).nis_ref;   % kdnis: EMA relative to its value at detection
            end
            S.env.nis(:, end + 1) = nl;
        end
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
    if C.mis.on && ~isempty(S.mis.stop)
        [S, done] = mis_check(S, C, k);
        if done
            return;
        end
    end
    if C.env.on && S.env.out
        return;                     % stage ENV: every estimator beyond e_stop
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
    case {'wind_mean', 'wind_gust'}
        % stage C3: one part of the 'wind' oracle (mean = the true low-pass wind; gust = the rest)
        wt = C.wbar + S.wg;
        wl = C.wbar;
        if ~isempty(C.wd)
            i1 = round(S.k*C.dt*C.wfs) + 1;
            wl = mean(C.wd(:, max(1, i1 - round(10*C.wfs)):i1), 2);
        end
        if strcmp(what, 'wind_mean')
            S.x(13:14) = wl;
        else
            S.x(15:16) = wt - wl;
        end
    case 'tilt_ba'
        S.x(5:6) = S.xt(5:6);
        dT = C.dT_end*min(max((S.k*C.dt - C.t_loss)/C.duration, 0), 1);   % 0 at t_loss
        S.x(8:9) = C.ie.ba0(1:2) + C.ie.ca(1:2)*dT + S.bam + C.ie.Sa(1:2, 3)*S.fb(3);
    case 'vel'
        S.x(3:4) = S.xt(3:4);
    case 'all'
        S = loss_reset(loss_reset(loss_reset(S, C, 'wind'), C, 'tilt_ba'), C, 'vel');
    otherwise
        error('wpn_simulate:ablate', 'Unknown ablation ''%s''.', what);
end
end

function R = mission_run(S, C, M)
% Stage P2 mission (analysis/staged/P2_criteria.md): S0 from t_loss; per W the return at the
% first loss and the hover; per T_cal the S1 / S2 re-entries and the oracles on the S1 state.
dt = C.dt;
v = C.mis.v;
Tr = C.mis.T_ramp;
Tv = C.mis.T_rev;
T0 = advance(S, C.k_loss, 'N2', C);
R = struct('t_loss', C.t_loss, 's_e', T0.mis.s_e, 'W', M.W, 'T_cal', M.T_cal);
if C.lin.on && C.lin.mixed && T0.lin.on
    % stage B1g: drag states of the linear filter at t_loss, with the truth's law (evaluation only)
    Lt = T0.lin;
    iD2 = Lt.Mpre.iD2;
    R.lin_tloss = struct('dD1', Lt.x(18:19), 'sD1', sqrt(diag(Lt.P(18:19, 18:19))), ...
        'dD2', Lt.x(iD2), 'sD2', sqrt(diag(Lt.P(iD2, iD2))), 'D1n', diag(Lt.Pcur.D1), ...
        'D2n', diag(Lt.Pcur.D2), 'D1t', diag(C.tm.drag.D1), 'D2t', diag(C.tm.drag.D2), ...
        'sD1_0', Lt.Pcur.sD1(:), 'sD2_0', Lt.Pcur.sD2(:));
end
if isfield(M, 'yaw_set') && ~isempty(M.yaw_set)
    % stage ENV: the yaw factors as branches of one flight at t_loss (identical up to there)
    for iy = 1:numel(M.yaw_set)
        [Cy, My] = yaw_variant(C, M, M.yaw_set(iy).post_sweep);
        R.S0(iy) = lstar(T0, Cy, My, M.W(1));
    end
    R.yaw = {M.yaw_set.name};
    return;
end
for iW = 1:numel(M.W)
    if isfield(M, 's0_oracle') && ~isempty(M.s0_oracle)
        R.S0(iW) = lstar(loss_reset(T0, C, M.s0_oracle), C, M, M.W(iW));   % stage E2 mechanism oracle
    else
        R.S0(iW) = lstar(T0, C, M, M.W(iW));
    end
end
if isfield(M, 'relearn') && ~isempty(M.relearn) && M.relearn
    R.mr = relearn_mission(T0, C, M);   % stage MR: return at once, re-learn in the GNSS zone, re-enter
    return;
end
if isfield(M, 'shadow_only') && M.shadow_only
    return;
end
Td = advance(T0, C.k_det, 'N2', C);
t_det = C.k_det*dt;
r0 = cur_ref(t_det, Td, C);
R.s_e_hat = Td.x(1);                % edge learned at the first loss (estimate at detection)
strat = {'S1', 'S2'};
if isfield(M, 'strategies') && ~isempty(M.strategies)
    strat = M.strategies;           % stage C1: subset of S1 / S2 / S2H / S2R
end
P_sw = 4*C.mis.amp/C.mis.rate;      % sweep period: an alternating sweep of whole periods ends at psi0
oracle = struct('O1', 'wind', 'O2', 'tilt_ba', 'O3', 'all', 'O1m', 'wind_mean', 'O1g', 'wind_gust');
for iW = 1:numel(M.W)
    W = M.W(iW);
    s_h = R.s_e_hat - (v*Tr/2 + W/2);
    B = Td;
    B.mis.seg = [t_det, r0(1), r0(3), -v, Tv];
    B.mis.t_sw = t_det;
    s_rev = r0(1) + r0(3)*Tv + (-v - r0(3))*Tv/2;
    t_dec = t_det + Tv + (s_rev - (s_h + v*Tr/2))/v;
    B.mis.seg(end + 1, :) = [t_dec, s_h + v*Tr/2, -v, 0, Tr];
    t_h0 = t_dec + Tr;
    k_h0 = round(t_h0/dt);
    B = advance(B, k_h0, 'N2', C);
    R.ret(iW) = struct('t_h0', t_h0, 's_h', s_h, 'regained', B.xt(1) < B.mis.s_e);
    for ic = 1:numel(M.T_cal)
        Tc = M.T_cal(ic);
        for is = 1:numel(strat)
            E = B;
            if strcmp(strat{is}, 'S3')
                % stage C2: cruise-leg recalibration instead of the hover: back along the course at v,
                % reverse (T_rev, zero net displacement), forward at v through s_h into the entry
                t_B = t_h0 + Tc/2 - Tr;
                s_B = s_h - v*Tr/2 - v*(t_B - t_h0 - Tr);
                E.mis.seg(end + 1, :) = [t_h0, s_h, 0, -v, Tr];
                E.mis.seg(end + 1, :) = [t_B, s_B, -v, v, Tv];
            else
                E.mis.seg(end + 1, :) = [t_h0 + Tc, s_h, 0, v, Tr];
            end
            switch strat{is}
                case 'S2'                   % P2: sweep over the whole hover
                    E.mis.sweep = [t_h0, t_h0 + Tc];
                case 'S2H'                  % C1: whole periods ending at psi0 at the entry, no settle
                    E.mis.sweep = [t_h0 + Tc - floor(Tc/P_sw)*P_sw, t_h0 + Tc];
                case 'S2R'                  % C1: whole periods from the hover start, then M.T_settle held
                    E.mis.sweep = [t_h0, t_h0 + floor((Tc - M.T_settle)/P_sw)*P_sw];
            end
            E.mis.stop = 'reenter';
            E.mis.out_seen = false;
            E = advance(E, k_h0 + round((Tc + Tr + M.reenter_max)/dt), 'N2', C);
            entered = strcmp(E.mis.result, 'entered');
            E.mis.stop = '';
            E.mis.result = '';
            nms = strat(is);
            if strcmp(strat{is}, 'S1') && M.oracles
                nms = [nms, {'O1', 'O2', 'O3'}];   % the oracles act on the S1 entry state
                if isfield(M, 'oracle_split') && M.oracle_split
                    nms = [nms, {'O1m', 'O1g'}];   % stage C3: mean / gust parts of O1
                end
            end
            for io = 1:numel(nms)
                nm = nms{io};
                if ~entered
                    r = lstar_none();
                elseif io == 1
                    r = lstar(E, C, M, W);
                else
                    r = lstar(loss_reset(E, C, oracle.(nm)), C, M, W);
                end
                r.err = entry_err(E, C);
                r.entered = entered;
                R.(nm)(iW, ic) = r;
            end
        end
    end
end
end

function R = relearn_mission(T0, C, M)
% Stage MR (analysis/staged/env/MR_criteria.md): GNSS lost at an unforeseen point; at its detection the vehicle
% turns back at once (P2's return: speed reversal over T_rev, minimum jerk; manoeuvre 0 nose held, 1 nose turned by
% 180 deg) and decelerates to a stop M.relearn_back before the edge it learned (its own estimate at the detection);
% GNSS regained on crossing the edge (true). For manoeuvre M.cal_man it then re-learns in the GNSS zone with P2's
% cruise leg (stage C2 S3: back along the course at v for about T_cal / 2, reversed, forward through the stop point
% at v; the flyer's own blocks run again while GNSS is there, WPN_SIMULATE S.kl) and re-enters; from the entry a
% straight branch to the horizon (no stop: errors logged, L* per W offline). Per manoeuvre: regained, the regain
% time, the flyer's largest error before it (1 Hz log), entered, the entry time, the branch (LSTAR output).
dt = C.dt;
v = C.mis.v;
Tr = C.mis.T_ramp;
Tv = C.mis.T_rev;
jb = C.main_bank + 1;               % the flyer's row of env.e (row 1: E0)
Td = advance(T0, C.k_det, 'N2', C);
t_det = C.k_det*dt;
r0 = cur_ref(t_det, Td, C);
pe = nav_xy(Td, C);
s_h = pe(1) - (v*Tr/2 + M.relearn_back);   % stop point before the edge the vehicle learned (its estimate)
s_rev = r0(1) + r0(3)*Tv + (-v - r0(3))*Tv/2;
t_dec = t_det + Tv + (s_rev - (s_h + v*Tr/2))/v;
t_h0 = t_dec + Tr;
k_h0 = round(t_h0/dt);
R = struct('man', {}, 't_det', {}, 'regained', {}, 't_regain', {}, 'emax_ret', {}, 'entered', {}, ...
    't_entry', {}, 'T_relearn', {}, 'S', {}, 'leg', {}, 'err', {}, 'fallback', {});
for y = M.ret_man
    B = Td;
    B.mis.seg = [t_det, r0(1), r0(3), -v, Tv];
    B.mis.t_sw = t_det;
    if y
        B.mis.yaw_turn = t_det;     % manoeuvre 1: the nose turns by 180 deg with the reversal
    end
    B.mis.seg(end + 1, :) = [t_dec, s_h + v*Tr/2, -v, 0, Tr];
    B.mis.W = Inf;                  % no violation stop: the errors are logged (env, 1 Hz)
    B.mis.k_entry = Td.k;
    B.mis.turned = true;
    B.mis.stop = 'trial';           % ends at the regain (true position back over the edge) or at k_h0
    B.mis.result = '';
    B.mis.k_hor = k_h0;
    if isfield(M, 'test_edge_shift') && ~isempty(M.test_edge_shift)
        B.mis.s_e = B.mis.s_e - M.test_edge_shift;   % TEST ONLY (tests of the NM fallback): the true edge moved back
    end
    if isfield(M, 'relearn_legs') && any(strcmp(M.relearn_legs, 'nm'))
        B.mis.rh_hold = [t_det, Inf];   % stage NM: no rehearsal from the detection until the calibration window ends
    end
    B = advance(B, k_h0, 'N2', C);
    o = struct('man', y, 't_det', t_det, 'regained', strcmp(B.mis.result, 'regained'), 't_regain', B.k*dt, ...
        'emax_ret', NaN, 'entered', false, 't_entry', NaN, 'T_relearn', NaN, 'S', [], 'leg', '', 'err', [], 'fallback', false);
    s_eh = pe(1);                   % the edge the vehicle learned (its estimate at the detection)
    t_hy = t_h0;
    k_hy = k_h0;
    s_hy = s_h;
    if ~o.regained && isfield(M, 'ret_until_regain') && M.ret_until_regain
        % stage NM: at the stop point and still no GNSS (the vehicle sees no fix): on back at v until the fixes
        % return, at most ret_max s; ret_settle s after the regain the reference is re-anchored on the filter's own
        % GNSS-aided estimate and the vehicle stops; the learned edge becomes the regain point (that estimate plus
        % the distance flown back since the regain)
        o.fallback = true;
        B.mis.seg(end + 1, :) = [t_h0, s_h, 0, -v, Tr];
        B.mis.k_hor = k_h0 + round(M.ret_max/dt);
        B.mis.result = '';
        B = advance(B, B.mis.k_hor, 'N2', C);
        if strcmp(B.mis.result, 'regained')
            t_r = B.k*dt;
            B.mis.stop = '';
            B.mis.result = '';
            ka = B.k + round(M.ret_settle/dt);
            B = advance(B, ka, 'N2', C);
            if C.main_bank > 0
                xa = B.bank(C.main_bank).x;
            else
                xa = B.x;
            end
            t_a = ka*dt;
            B.mis.seg(end + 1, :) = [t_a, xa(1), xa(3), 0, Tr];
            s_hy = xa(1) + xa(3)*Tr/2;
            s_eh = xa(1) + v*(t_a - t_r);
            t_hy = t_a + Tr;
            k_hy = round(t_hy/dt);
            o.regained = true;
            o.t_regain = t_r;
        end
    end
    if ~isempty(B.env.t)
        e = B.env.e(jb, :);
        o.emax_ret = max([0, e(B.env.t <= o.t_regain - C.t_loss)]);
    end
    legs = {'cruise'};
    if isfield(M, 'relearn_legs') && ~isempty(M.relearn_legs)
        legs = M.relearn_legs;      % stage M8: the re-learning legs flown from the same regain state
    end
    if y == M.cal_man && o.regained
        B.mis.stop = '';
        B.mis.result = '';
        B = advance(B, k_hy, 'N2', C);   % to the stop point, in the GNSS zone
        for il = 1:numel(legs)
            q = o;
            q.leg = legs{il};
            [q.entered, q.t_entry, q.T_relearn, q.S, q.err] = relearn_leg(B, C, M, legs{il}, t_hy, k_hy, s_hy, s_eh);
            R(end + 1) = q; %#ok<AGROW>
        end
        continue;
    end
    R(end + 1) = o; %#ok<AGROW>
end
end

function [entered, t_entry, T_rl, Sb, err] = relearn_leg(B, C, M, leg, t_h0, k_h0, s_h, s_eh)
% One re-learning leg from the stop point (B at k_h0, at rest at s_h, GNSS back), then the re-entry and the second
% pass. 'cruise' (stage MR): back along the course at v while the flyer's own wind estimate (static + gust) still
% moves by more than relearn_tol over relearn_lag s, between relearn_Tmin and relearn_Tmax; then reversed (T_rev)
% and forward through the stop point into the zone. 'f8' (stage M8): loops of the pre-loss figure-eight (C.qb.traj:
% half width, loop time; heading held) on the stop point, mirrored away from the edge, until the loop-end wind
% estimate moves by less than relearn_tol from the previous loop end (at least relearn_Tmin, at most relearn_Tmax);
% then from rest at the stop point up to v (T_ramp) into the zone; no rehearsal starts from the figure-eight's
% start to the end of that speed-up. err: the flyer's errors at the entry (truth for the log only, ENTRY_ERR).
dt = C.dt;
v = C.mis.v;
Tr = C.mis.T_ramp;
Tv = C.mis.T_rev;
n1 = round(1/dt);
switch leg
    case 'cruise'
        B.mis.seg(end + 1, :) = [t_h0, s_h, 0, -v, Tr];
        kk = k_h0;
        wh = zeros(2, 0);
        while true
            kk = kk + n1;
            B = advance(B, kk, 'N2', C);
            xf = B.bank(C.main_bank).x;
            wh(:, end + 1) = xf(13:14) + xf(15:16); %#ok<AGROW>
            el = kk*dt - t_h0;
            if el >= M.relearn_Tmax || (el >= M.relearn_Tmin && size(wh, 2) > M.relearn_lag && ...
                    norm(wh(:, end) - wh(:, end - M.relearn_lag)) < M.relearn_tol)
                break;
            end
        end
        t_c = kk*dt;
        rc = cur_ref(t_c, B, C);
        B.mis.seg(end + 1, :) = [t_c, rc(1), rc(3), v, Tv];
        k_max = kk + round((2*(t_c - t_h0) + Tv + M.reenter_max)/dt);
    case 'f8'
        tr = C.qb0.traj;
        T8 = tr.t_stop - tr.t_start;
        B.mis.f8 = [t_h0, T8, s_h, tr.amp, Inf];
        B.mis.rh_hold = [t_h0, Inf];
        kk = k_h0;
        wl = zeros(2, 0);
        nl = 0;
        while true
            nl = nl + 1;
            kk = k_h0 + round(nl*T8/dt);
            B = advance(B, kk, 'N2', C);
            xf = B.bank(C.main_bank).x;
            wl(:, end + 1) = xf(13:14) + xf(15:16); %#ok<AGROW>
            el = nl*T8;
            if el + T8 > M.relearn_Tmax || (el >= M.relearn_Tmin && nl >= 2 && ...
                    norm(wl(:, end) - wl(:, end - 1)) < M.relearn_tol)
                break;
            end
        end
        t_c = t_h0 + nl*T8;
        B.mis.f8(5) = nl;
        B.mis.rh_hold(2) = t_c + Tr;
        B.mis.seg(end + 1, :) = [t_c, s_h, 0, v, Tr];
        k_max = kk + round((Tr + M.relearn_back/v + M.reenter_max)/dt);
    case 'nm'
        % stage NM (NM_criteria.md): back leg (nose held, backwards at v for T_fwd, then a stop at s_f), figure-eight
        % loops on s_f (settling rule at the loop ends, 2-4 loops), then from rest up to v and forward through s_h into
        % the zone. Every flyer calibrates its drag on the window LAST figure-eight loop + speed-up + cal_tail s
        % (E1G_POST cal_post; as the validated pre-loss window of stage DR: one loop + speed-up + 10 s). No rehearsal
        % starts from the detection to the end of that window, nor later than its own length before the planned
        % crossing of the learned edge (rh_last)
        Tf = M.nm_Tfwd;
        s_f = s_h - v*Tf;
        t_d = t_h0 + Tf;                % back: up to -v over Tr, cruise, down to 0 at s_f at t_d + Tr
        B.mis.seg(end + 1, :) = [t_h0, s_h, 0, -v, Tr];
        B.mis.seg(end + 1, :) = [t_d, s_f + v*Tr/2, -v, 0, Tr];
        t8 = t_d + Tr;
        k8 = round(t8/dt);
        B.mis.rh_hold = [min([B.mis.rh_hold, t_h0]), Inf];
        B = advance(B, k8, 'N2', C);
        tr = C.qb0.traj;
        T8 = tr.t_stop - tr.t_start;
        B.mis.f8 = [t8, T8, s_f, tr.amp, Inf];
        if isfield(M, 'nm_f8_amp') && ~isempty(M.nm_f8_amp)
            B.mis.f8(4) = M.nm_f8_amp;  % stage YC: the calibration figure-eight's half width [m] (wider: a wider airspeed band)
        end
        if isfield(M, 'nm_f8_yaw') && M.nm_f8_yaw
            B.mis.f8_yaw = C.f8yaw;     % stage YC (YC_criteria.md, the user 2026-12-01): heading changes in the calibration
        end                             % figure-eight only (GNSS available), never in normal flight
        cal_all = isfield(M, 'nm_cal_all') && M.nm_cal_all;   % stage YC: calibrate on ALL loops, not the last one
        ad = isfield(M, 'nm_f8_adapt') && ~isempty(M.nm_f8_adapt);   % stage CF (method 2): the flyer sizes its loops
        if ad
            assert(cal_all && C.main_bank > 0, 'wpn_simulate:f8', 'the adaptive figure-eight needs cal_all and a main flyer');
            B.mis.f8_amps = B.mis.f8(4);
            B.mis.f8_claim = zeros(1, 0);
            B.mis.f8_n = zeros(1, 0);
        end
        wl = zeros(2, 0);
        nl = 0;
        while true
            nl = nl + 1;
            t_l = t8 + (nl - 1)*T8;     % this loop's start: the calibration window opens here (it is the last loop
            for ib = 1:numel(B.bank)    % unless the settling rule asks for another; then it reopens on that one)
                if ~isempty(B.bank(ib).e1) && ~(cal_all && nl > 1)
                    B.bank(ib).e1.g.cal_post = [t_l, Inf];
                    B.bank(ib).e1.Uc = zeros(2, 0);
                    B.bank(ib).e1.Wc = zeros(2, 0);
                    B.bank(ib).e1.Pc = zeros(1, 0);
                    B.bank(ib).e1.Ac = zeros(2, 0);
                    B.bank(ib).e1.Tc = zeros(1, 0);
                    B.bank(ib).e1.cal_pd = false;
                end
            end
            kk = k8 + round(nl*T8/dt);
            B = advance(B, kk, 'N2', C);
            xf = B.bank(C.main_bank).x;
            wl(:, end + 1) = xf(13:14) + xf(15:16); %#ok<AGROW>
            el = nl*T8;
            settled = nl >= M.nm_loops(1) && norm(wl(:, end) - wl(:, end - 1)) < M.relearn_tol;
            if ad
                [B, wide] = f8_adapt(B, C, M.nm_f8_adapt, nl);
                if nl >= M.nm_f8_adapt.max_loops || (settled && ~wide)
                    break;
                end
            elseif nl >= M.nm_loops(2) || settled
                break;
            end
        end
        t_c = t8 + nl*T8;
        B.mis.f8(5) = nl;
        t_w = t_c + Tr + M.nm_cal_tail;  % end of the calibration window
        B.mis.rh_hold(2) = t_w;
        for ib = 1:numel(B.bank)
            if ~isempty(B.bank(ib).e1)
                B.bank(ib).e1.g.cal_post(2) = t_w;
            end
        end
        B.mis.seg(end + 1, :) = [t_c, s_f, 0, v, Tr];
        t_x = t_c + Tr + (s_eh - s_f - v*Tr/2)/v;   % planned crossing of the learned edge
        Em = B.bank(C.main_bank).e1;    % no rehearsal starts later than its own length before t_x
        if ~isempty(Em) && isfield(Em.g, 'reh_chk')
            B.mis.rh_last = t_x - Em.g.reh_chk(end);
        end
        t_h0 = t8;                      % T_relearn below: the figure-eight time (the back leg is fixed)
        k_max = kk + round((Tr + (s_eh - s_f + v*Tr/2)/v + M.reenter_max)/dt);
end
T_rl = t_c - t_h0;
B.mis.stop = 'reenter';
B.mis.out_seen = false;
B = advance(B, k_max, 'N2', C);
entered = strcmp(B.mis.result, 'entered');
B.mis.stop = '';
B.mis.result = '';
t_entry = NaN;
Sb = [];
err = [];
if entered
    t_entry = B.k*dt;
    Bf = B;
    if C.main_bank > 0
        Bf.x = B.bank(C.main_bank).x;   % the flyer's own state
    end
    err = entry_err(Bf, C);
    assert(B.k + C.mis.k_hor <= size(C.Ngnss, 2), 'wpn_simulate:draws', ...
        'the final pass (to step %d) outlasts the noise draws (%d steps): raise opt.mission.T_extra', ...
        B.k + C.mis.k_hor, size(C.Ngnss, 2));
    Sb = lstar(B, C, M, 1e9);       % straight from the entry, every error logged to the horizon
    if isfield(M, 'nm_ret') && ~isempty(M.nm_ret)
        % stage RQ (analysis/staged/env/RQ_criteria.md): out and back from the entry, per corridor W: the deepest true
        % depth from which the flyer turns back and regains GNSS without leaving W/2 (bisection to M.nm_ret.tol m)
        Mr = M;
        Mr.return_mode = 'bisect';
        Mr.tol = M.nm_ret.tol;
        Sb.ret = struct('W', {}, 'Lc', {}, 'Lr', {}, 'trials', {});
        for Wr = M.nm_ret.W(:).'
            orr = lstar(B, C, Mr, Wr);
            Sb.ret(end + 1) = struct('W', Wr, 'Lc', orr.Lc, 'Lr', orr.Lr, 'trials', orr.trials);
        end
    end
end
end

function o = lstar(E, C, M, W)
% L*_cross (straight from the entry E) and L*_return (out-and-back trials) for corridor W.
kE = E.k;
B = mis_branch(E, C, W, Inf);
if isfield(M, 'post_sweep') && ~isempty(M.post_sweep) && isempty(B.mis.sweep)
    t_s = C.k_det*C.dt + M.post_sweep.delay;
    dur = Inf;
    if isfield(M.post_sweep, 'duration') && ~isempty(M.post_sweep.duration)
        dur = M.post_sweep.duration;   % stage E2: finite burst, heading reference back to psi0 after
    end
    B.mis.sweep = [t_s, t_s + dur];   % stage R0: sweep from detection (+ delay)
end
B.mis.stop = 'cross';
B = advance(B, B.mis.k_hor, 'N2', C);
o = lstar_none();
o.Lc = B.mis.L;
if C.env.on
    o.env = B.env;              % stage ENV: deviation of E0 (row 1) and the bank, 1 Hz after t_loss
end
o.Lc_cens = strcmp(B.mis.result, 'censored');
o.T_true = B.mis.t_viol - kE*C.dt;
o.L_lin = B.mis.L_lin;
o.diverged = B.diverged;
tr = zeros(0, 3);
switch M.return_mode
    case 'bisect'
        lo = 0;
        hi = o.Lc;
        [ok, ce] = trial(E, C, W, 0);   % turn at the entry (criteria revision 3)
        tr(end + 1, :) = [0 ok ce];
        if ~ok
            hi = 0;
        end
        while hi - lo > M.tol
            d = (lo + hi)/2;
            [ok, ce] = trial(E, C, W, d);
            tr(end + 1, :) = [d ok ce]; %#ok<AGROW>
            if ok
                lo = d;
            else
                hi = d;
            end
        end
        o.Lr = lo;
    case {'grid', 'grid_full'}
        d = M.grid;
        while d <= ceil(o.Lc/M.grid)*M.grid
            [ok, ce] = trial(E, C, W, d);
            tr(end + 1, :) = [d ok ce]; %#ok<AGROW>
            if ~ok && isnan(o.Lr)
                o.Lr = d;           % smallest violated depth on the grid
                if strcmp(M.return_mode, 'grid')
                    break;
                end
            end
            d = d + M.grid;
        end
end
if strcmp(M.return_mode, 'tgrid')
    % stage RT (analysis/staged/env/RT_criteria.md): out-and-back trials, the turn at a time tau after the
    % loss on the grid M.ret_grid, per corridor width M.ret_W, stopped at the first failure; rows
    % [W, tau, ok, censored]
    if isfield(M, 'ret_yaw') && ~isempty(M.ret_yaw)
        % stage YR: per manoeuvre (0 nose held, flown backwards; 1 nose turned by 180 deg); rows
        % [W, yaw, tau, ok, censored, |true heading change at the trial's end| rad]
        tr = zeros(0, 6);
        for yw = M.ret_yaw
            for W2 = M.ret_W
                for tau = M.ret_grid
                    [ok, ce, dp] = ttrial(E, C, W2, tau, M, yw);
                    tr(end + 1, :) = [W2, yw, tau, ok, ce, dp]; %#ok<AGROW>
                    if ~ok
                        break;
                    end
                end
            end
        end
    else
        tr = zeros(0, 4);
        for W2 = M.ret_W
            for tau = M.ret_grid
                [ok, ce] = ttrial(E, C, W2, tau, M);
                tr(end + 1, :) = [W2, tau, ok, ce]; %#ok<AGROW>
                if ~ok
                    break;
                end
            end
        end
    end
end
o.trials = tr;
o.Lr_cens = any(tr(:, min(size(tr, 2), 5)) == 1);
end

function [ok, ce, dpsi] = ttrial(E, C, W, tau, M, yaw)
% Stage RT: out-and-back from the entry E, the turn at time tau after E (the flying filter's own decision
% time; the branch equals the straight branch up to the turn); ok if the true position is back in the GNSS
% zone before the flying filter's error exceeds W/2 in the denied zone (1 Hz) and within the trial horizon
% 2 tau + 2 T_rev + M.ret_slack (not back by then: a failure, 'censored').
B = mis_branch(E, C, W, Inf);
B.mis.turn_t = E.k*C.dt + tau;
if nargin >= 6 && yaw
    B.mis.turn_yaw = true;          % stage YR: the turn also yaws the nose by 180 deg
end
B.mis.stop = 'trial';
B.mis.k_hor = E.k + round((2*tau + 2*C.mis.T_rev + M.ret_slack)/C.dt);
B = advance(B, B.mis.k_hor, 'N2', C);
ok = strcmp(B.mis.result, 'regained');
ce = strcmp(B.mis.result, 'censored');
dpsi = abs(wrap_pi(B.xt(7) - C.psi0));   % stage YR check: true heading change at the trial's end [rad]
end

function o = lstar_none()
o = struct('Lc', NaN, 'L_lin', NaN, 'Lc_cens', false, 'T_true', NaN, 'diverged', NaN, 'Lr', NaN, 'Lr_cens', false, ...
    'trials', zeros(0, 3), 'err', [], 'entered', false);
end

function [ok, ce] = trial(E, C, W, d)
% Out-and-back to true depth d from the entry E: ok if GNSS is regained without violation.
B = mis_branch(E, C, W, d);
B.mis.stop = 'trial';
B = advance(B, B.mis.k_hor, 'N2', C);
ok = strcmp(B.mis.result, 'regained');
ce = strcmp(B.mis.result, 'censored');
end

function B = mis_branch(E, C, W, d)
B = E;
B.mis.W = W;
B.mis.k_entry = E.k;
B.mis.k_hor = E.k + C.mis.k_hor;
B.mis.turn_d = d;
B.mis.turn_t = Inf;
B.mis.turn_yaw = false;
B.mis.yaw_turn = [];
B.mis.turned = false;
B.mis.result = '';
B.mis.L = NaN;
B.mis.t_viol = NaN;
B.mis.L_lin = NaN;
end

function e = entry_err(E, C)
% Errors at the entry: wind (mean + gust state vs truth), tilt, effective accelerometer bias.
dT = C.dT_end*min(max((E.k*C.dt - C.t_loss)/C.duration, 0), 1);
ba = C.ie.ba0(1:2) + C.ie.ca(1:2)*dT + E.bam + C.ie.Sa(1:2, 3)*E.fb(3);
e = struct('wind', norm(E.x(13:14) + E.x(15:16) - (C.wbar + E.wg)), 'tilt', norm(E.x(5:6) - E.xt(5:6)), ...
    'ba', norm(E.x(8:9) - ba), 'nav', norm(E.x(1:2) - E.xt(1:2)));
% stage C1 diagnostics: heading estimate error, true heading off the course heading, velocity
% error, E0 drag scale against the truth / nominal D2 ratio (quadratic truth)
e.psi_est = abs(wrap_pi(E.x(7) - E.xt(7)));
e.psi_course = abs(wrap_pi(E.xt(7) - C.psi0));
e.vel = norm(E.x(3:4) - E.xt(3:4));
e.kd = E.x(22:23) - diag(C.tm.drag.D2)./diag(C.em.drag.D2);
end

function [S, done] = mis_check(S, C, k)
% Stop rules of the mission branches (after step k).
M = S.mis;
done = false;
t1 = k*C.dt;
inz = S.xt(1) >= M.s_e;
switch M.stop
    case 'reenter'
        if ~inz
            M.out_seen = true;
        elseif M.out_seen
            M.result = 'entered';
            done = true;
        end
    case {'cross', 'trial'}
        if ~M.turned && ((isfinite(M.turn_d) && S.xt(1) - M.s_e >= M.turn_d) || t1 >= M.turn_t)
            r = cur_ref(t1, S, C);
            M.seg(end + 1, :) = [t1, r(1), r(3), -C.mis.v, C.mis.T_rev];
            if M.turn_yaw
                M.yaw_turn = t1;    % stage YR: the heading reference turns by 180 deg over the same T_rev
            end
            M.t_sw = min(M.t_sw, t1);
            M.turned = true;
        end
        if C.lin.on && strcmp(M.stop, 'cross')
            if inz && k > M.k_entry && mod(k - M.k_entry, C.n_log) == 0
                r = cur_ref(t1, S, C);
                if isnan(M.L) && norm(S.xt(1:2) - S.x(1:2)) > M.W/2
                    M.L = S.xt(1) - M.s_e;
                    M.t_viol = t1;
                end
                if isnan(M.L_lin) && norm(S.xt(1:2) - r(1:2) - S.lin.x(1:2)) > M.W/2
                    M.L_lin = S.xt(1) - M.s_e;
                end
                if ~isnan(M.L) && ~isnan(M.L_lin)
                    M.result = 'violation';
                    done = true;
                end
            end
            if ~done && k >= M.k_hor
                M.result = 'censored';
                if isnan(M.L)
                    M.L = S.xt(1) - M.s_e;
                end
                if isnan(M.L_lin)
                    M.L_lin = S.xt(1) - M.s_e;
                end
                done = true;
            end
        elseif inz && k > M.k_entry && mod(k - M.k_entry, C.n_log) == 0 && norm(S.xt(1:2) - nav_xy(S, C)) > M.W/2
            M.result = 'violation';
            M.L = S.xt(1) - M.s_e;
            M.t_viol = t1;
            done = true;
        elseif strcmp(M.stop, 'trial') && M.turned && ~inz
            M.result = 'regained';
            done = true;
        elseif k >= M.k_hor
            M.result = 'censored';
            M.L = S.xt(1) - M.s_e;
            done = true;
        end
end
S.mis = M;
end

function p = nav_xy(S, C)
% Horizontal position estimate of the filter that flies the vehicle (stage RT: the bank member when one flies).
if C.main_bank > 0
    p = S.bank(C.main_bank).x(1:2);
else
    p = S.x(1:2);
end
end

function ref = cur_ref(t, S, C)
if t >= S.mis.t_sw
    ref = mis_ref(t, S.mis, C);
else
    ref = wpr_reference(t, C.qb, C.wb, Inf);
end
end

function ref = mis_ref(t, M, C)
% Mission reference along the path (course North): minimum-jerk velocity segments
% [t0, s0, v_a, v_b, T]; heading psi0, alternating sweep inside M.sweep.
i = find(M.seg(:, 1) <= t, 1, 'last');
g = M.seg(i, :);
tau = t - g(1);
T = g(5);
dv = g(4) - g(3);
if tau < T
    x = tau/T;
    s = g(2) + g(3)*tau + dv*T*(2.5*x^4 - 3*x^5 + x^6);
    sd = g(3) + dv*(10*x^3 - 15*x^4 + 6*x^5);
    sdd = dv/T*(30*x^2 - 60*x^3 + 30*x^4);
else
    s = g(2) + g(3)*T + dv*T/2 + g(4)*(tau - T);
    sd = g(4);
    sdd = 0;
end
ref = zeros(8, 1);
ref(1) = s;
ref(3) = sd;
ref(5) = sdd;
ref(7) = C.psi0;
if isfield(M, 'yaw_turn') && ~isempty(M.yaw_turn) && t >= M.yaw_turn
    % stage YR: nose turned by 180 deg with the speed reversal (minimum jerk over T_rev), then held
    x = min((t - M.yaw_turn)/C.mis.T_rev, 1);
    ref(7) = wrap_pi(C.psi0 + pi*(10*x^3 - 15*x^4 + 6*x^5));
    ref(8) = pi/C.mis.T_rev*(30*x^2 - 60*x^3 + 30*x^4)*(x < 1);
end
if ~isempty(M.sweep) && t >= M.sweep(1) && t < M.sweep(2)
    [ref(7), ref(8)] = yaw_ref(t - M.sweep(1), C);
end
if isfield(M, 'f8') && ~isempty(M.f8) && t >= M.f8(1) && t < M.f8(1) + M.f8(2)*M.f8(5)
    % stage M8: n loops of the pre-loss figure-eight (P2D_REFERENCE's Gerono lemniscate, half width A, loop time T8,
    % rest to rest), centred on the stop point s_c (it spans s_c +- A along the course: the back leg keeps it far
    % from the edge, NM Tfwd 150 s at 5 m/s); heading psi0 held
    T8 = M.f8(2);
    A = M.f8(4);
    if isfield(M, 'f8_amps') && ~isempty(M.f8_amps)
        % stage CF (method 2): the half width of the current loop, chosen by the flyer after each loop (F8_ADAPT); the
        % loops are rest to rest, so a change at a loop's start is smooth
        A = M.f8_amps(min(floor((t - M.f8(1))/T8) + 1, numel(M.f8_amps)));
    end
    u = mod(t - M.f8(1), T8)/T8;
    phi = 2*pi*u - sin(2*pi*u);
    dphi = 2*pi*(1 - cos(2*pi*u))/T8;
    ddphi = (2*pi)^2*sin(2*pi*u)/T8^2;
    ref(1:2) = [M.f8(3); 0] + A*[-sin(phi); sin(2*phi)/2];
    ref(3:4) = A*[-cos(phi); cos(2*phi)]*dphi;
    ref(5:6) = A*([sin(phi); -2*sin(2*phi)]*dphi^2 + [-cos(phi); cos(2*phi)]*ddphi);
    ref(7) = C.psi0;
    ref(8) = 0;
    if isfield(M, 'f8_yaw') && ~isempty(M.f8_yaw)
        % stage YC: heading psi0 + a sin(2 pi n u) over each loop; the heading returns to psi0 at the loop ends, but
        % its rate there is a 2 pi n / T8 (a step from / to 0 at the first loop's start and the last loop's end)
        ay = M.f8_yaw(1);
        ny = M.f8_yaw(2);
        ref(7) = wrap_pi(C.psi0 + ay*sin(2*pi*ny*u));
        ref(8) = ay*2*pi*ny/T8*cos(2*pi*ny*u);
    end
end
end

function S = lin_step(S, C, k, gyro, acc, zg)
% Stage A1d shadow: the A1c linear filter (d) on the simulator's sensor readings (50 Hz blocks).
% Stage B1-diag: C.lin.relin '' (as A1e / B1), 'loss' (one refresh of the operating point at
% the first block after t_loss), 'nl' (drag at the current airspeed estimate each block, refresh
% every C.lin.n_rl blocks); C.lin.base.D1 set: linear drag law (oracle V3).
t1 = k*C.dt;
L = S.lin;
if ~L.on
    if t1 < C.lin.t_s
        return;
    end
    ref = cur_ref(t1, S, C);
    P = C.lin.base;
    P.v0 = ref(3:4);
    P.wbar = S.x(13:14) + S.x(15:16);   % E0's wind at t_s: the linearisation point
    if C.lin.e0_drag
        P.D2 = C.em.drag.D2(1:2, 1:2)*diag(S.x(22:23));   % stage B1: E0's drag model, not the truth's
    end
    if C.lin.mixed
        % stage B1g: E0's drag magnitude at V_ref split by the B2a share; D1, D2 as states
        Mg = diag(P.D2);
        P.mixed = true;
        P.D1 = diag(C.lin.mix.share.*Mg*C.lin.mix.V_ref);
        P.D2 = diag((1 - C.lin.mix.share).*Mg);
        P.sD1 = C.lin.mix.rD1*diag(P.D1);
        P.sD2 = C.lin.mix.rD2*diag(P.D2);
    end
    L = lin_point(L, P);
    x = zeros(L.Mpre.n, 1);
    x(1:2) = S.x(1:2) - ref(1:2);
    x(3:4) = S.x(3:4) - P.v0;
    x(5:6) = S.x(5:6) - L.th0;
    x(7:8) = S.x(8:9);
    x(11:12) = [-S.x(11); S.x(10)];     % tilt-rate gyro bias at heading 0
    x(18:19) = S.x(22:23) - 1;
    if C.lin.e0_drag || C.lin.mixed
        x(18:19) = 0;                   % E0's drag scale is already in P.D2 (B1g: delta D1 = 0)
    end
    L.x = x;
    L.P = a1c_prior(P);
    L.on = true;
    L.acc = zeros(2, 1);
    L.u = zeros(2, 1);
    L.cnt = 0;
    L.gnss = [];
    L.nblk = 0;
    L.post = false;
end
L.acc = L.acc + acc;
L.u = L.u + [-gyro(2); gyro(1)];
L.cnt = L.cnt + 1;
if ~isempty(zg)
    L.gnss = zg;
end
if L.cnt == C.lin.n_l
    post = k > C.k_loss;
    L.nblk = L.nblk + 1;
    if (strcmp(C.lin.relin, 'loss') && post && ~L.post) || ...
            (strcmp(C.lin.relin, 'nl') && mod(L.nblk, C.lin.n_rl) == 0)
        L = lin_refresh(L, cur_ref(t1, S, C));
    end
    L.post = post;
    M = L.Mpre;
    if post
        M = L.Mpost;
    end
    dtl = C.lin.n_l*C.dt;
    nl = strcmp(C.lin.relin, 'nl');
    e = zeros(2, 1);
    if nl
        e = lin_nlres(L, L.x);          % drag beyond first order at the current estimate
    end
    x = M.Phi*L.x;
    x(3:4) = x(3:4) + e*dtl;
    x(5:6) = x(5:6) + L.u/L.cnt*dtl;    % gyro tilt rate (input)
    P = M.Phi*L.P*M.Phi.' + M.Qd;
    Ha = M.Ha;
    e = zeros(2, 1);
    if nl
        [e, A] = lin_nlres(L, x);
        Ha(:, 3:4) = A/L.m;
        Ha(:, 13:15) = -A/L.m*L.Rw*L.Cg;
        Ha(:, 16:17) = -A/L.m;
    end
    [x, P] = lin_upd(x, P, (L.acc/L.cnt - L.f0) - M.Ha*x - e, Ha, M.Ra, C.lin.consider);
    if ~isempty(L.gnss)
        r = cur_ref(t1, S, C);
        [x, P] = lin_upd(x, P, L.gnss - r(1:2) - M.Hg*x, M.Hg, M.Rg, C.lin.consider);
    end
    L.x = x;
    L.P = P;
    L.acc(:) = 0;
    L.u(:) = 0;
    L.cnt = 0;
    L.gnss = [];
end
S.lin = L;
end

function L = lin_point(L, P)
% Operating point of the linear filter: models, nominal specific force, tilt, wind frame.
L.Pcur = P;
L.Mpre = a1b_model(P, false);
L.Mpost = a1b_model(P, true);
va = P.v0 - P.wbar;
L.f0 = lin_drag(P, va);             % nominal horizontal specific force
L.th0 = -L.f0/P.g;
L.v0 = P.v0;
L.w0 = P.wbar;
L.m = P.m;
rw = P.wbar/max(norm(P.wbar), eps);
if norm(P.wbar) < eps
    rw = [1; 0];
end
L.Rw = [rw, [-rw(2); rw(1)]];       % mean-wind frame of the gust (as A1B_MODEL)
L.Cg = L.Mpre.Cg;
L.A0 = lin_jac(P, va);
end

function L = lin_refresh(L, ref)
% Stage B1-diag: new operating point at the reference velocity and the filter's own mean-wind
% estimate; deviations re-expressed about it, covariance kept.
x = L.x;
v = L.v0 + x(3:4);
th = L.th0 + x(5:6);
P = L.Pcur;
P.v0 = ref(3:4);
P.wbar = L.w0 + x(16:17);
L = lin_point(L, P);
x(3:4) = v - L.v0;
x(5:6) = th - L.th0;
x(16:17) = 0;
L.x = x;
end

function f = lin_drag(P, va)
% Horizontal specific force of the filter's drag law (quadratic, linear when P.D1 is set,
% mixed D1 v + D2 |v| v when P.mixed).
if isfield(P, 'mixed') && P.mixed
    f = -(P.D1*va + norm(va)*P.D2*va)/P.m;
elseif isfield(P, 'D1') && ~isempty(P.D1)
    f = -P.D1*va/P.m;
else
    f = -P.D2*(norm(va)*va)/P.m;
end
end

function A = lin_jac(P, va)
% Drag force Jacobian d(drag)/d(v_a) of the filter's law (as A1B_MODEL).
if isfield(P, 'mixed') && P.mixed
    s = norm(va);
    A = -(P.D1 + P.D2*(s*eye(2) + (va*va.')/max(s, eps)));
elseif isfield(P, 'D1') && ~isempty(P.D1)
    A = -P.D1;
else
    s = norm(va);
    A = -P.D2*(s*eye(2) + (va*va.')/max(s, eps));
end
end

function [e, A] = lin_nlres(L, x)
% Drag at the airspeed estimate of x minus its first-order model about the operating point;
% A = Jacobian at the estimate.
w = L.w0 + x(16:17) + L.Rw*L.Cg*x(13:15);
va = L.v0 + x(3:4) - w;
va0 = L.v0 - L.w0;
e = lin_drag(L.Pcur, va) - L.f0 - L.A0/L.m*(va - va0);
A = lin_jac(L.Pcur, va);
end

function [x, P] = lin_upd(x, P, nu, H, R, consider)
K = P*H.'/(H*P*H.' + R);
K(consider, :) = 0;
x = x + K*nu;
I = eye(numel(x));
P = (I - K*H)*P*(I - K*H).' + K*R*K.';
P = (P + P.')/2;
end

function xh = lin_full(S, C, t)
% Stage A1e: E0's state vector with p, v, tilt and wind replaced by the linear filter's.
L = S.lin;
r = cur_ref(t, S, C);
xh = S.x;
xh(1:2) = r(1:2) + L.x(1:2);
xh(3:4) = L.v0 + L.x(3:4);
xh(5:6) = L.th0 + L.x(5:6);
xh(13:14) = L.w0 + L.x(16:17) + L.Rw*L.Cg*L.x(13:15);
xh(15:16) = 0;
end

function [psi, psi_dot] = yaw_ref(t, C)
% Heading reference inside a mission sweep window: 'alternating' (YAW_POLICY, amp / rate) or, stage
% ENV, 'turn': one heading change of C.mis.amp [rad] at C.mis.rate, then held.
switch C.mis.yaw_mode
    case 'turn'
        a = C.mis.amp;
        tt = abs(a)/C.mis.rate;
        if t < tt
            psi = C.psi0 + sign(a)*C.mis.rate*t;
            psi_dot = sign(a)*C.mis.rate;
        else
            psi = C.psi0 + a;
            psi_dot = 0;
        end
    otherwise
        [psi, psi_dot] = yaw_policy('alternating', t, C.psi0, C.mis.amp, C.mis.rate);
end
end

function z = env_train_sample(S, C, acc, k)
% Stage ENV0b: [t; vr_hat (2); y (2); vg (2); yg (2); vr_true (2); r_true (2)] (13 x 1); stage TI-1 appends
%   the horizontal accelerometer reading acc (2, body) and E0's bias estimate b_a_hat (2); stage TI-2
%   appends the truth wind C.wbar + S.wg (2, NED; evaluation only, never used by a filter): 19 x 1.
%   vr_hat = R_hat' (v_hat - w_hat), y = acc - b_a_hat - f_d(vr_hat) / m: E0's own air velocity and
%   residual (the filter label). vg = R_hat' v_hat, yg = acc - b_a_hat - f_d(vg) / m: the still-air
%   label (air velocity = GNSS-aided ground velocity). E0's physical drag model with the drag-scale
%   states applied. vr_true and r_true = (f_truth(vr_true) - f_model(vr_true)) / m: the truth's air
%   velocity and residual (evaluation only, never used by a filter).
em = C.em;
x = S.x;
R = rot2d(x(7));
dm = em.drag;
D2k = dm.D2.*[x(22), x(23)];
vr = R.'*(x(3:4) - x(13:14) - x(15:16));
y = acc - x(8:9) + (dm.d0 + dm.D1*vr + norm(vr)*(D2k*vr))/em.m;
vg = R.'*x(3:4);
yg = acc - x(8:9) + (dm.d0 + dm.D1*vg + norm(vg)*(D2k*vg))/em.m;
Rt = rot2d(S.xt(7));
vt = Rt.'*(S.xt(3:4) - C.wbar - S.wg);
tm = C.tm.drag;
ft = -(tm.d0 + tm.D1*vt + norm(vt)*(tm.D2*vt));
fm = -(dm.d0 + dm.D1*vt + norm(vt)*(dm.D2*vt));
z = [k*C.dt; vr; y; vg; yg; vt; (ft - fm)/em.m; acc; x(8:9); C.wbar + S.wg];
if C.gv
    z = [z; S.zv; x(7)];            % stage G1: GNSS velocity (NED, NaN between fixes), E0's heading
end
if isfield(C, 'e1_ix') && C.e1_ix > 0
    % stage E1a: E1g's air velocity (body), drag scales, their covariance (xx, yy, xy), its current gust
    % intensity and abstention flag, its accelerometer white-noise estimate (rows 23:33)
    B = S.bank(C.e1_ix);
    E = B.e1;
    z = [z; rot2d(B.x(7)).'*(B.x(3:4) - B.x(13:14) - B.x(15:16)); B.x(22:23); B.P(22, 22); B.P(23, 23); ...
        B.P(22, 23); E.s; E.abst; E.dn];
end
end

function [Cy, My] = yaw_variant(C, M, ps)
% Stage ENV: context and mission of one yaw-factor branch; ps = post_sweep struct or [] (heading held).
Cy = C;
My = M;
My.post_sweep = ps;
if ~isempty(ps)
    Cy.mis.amp = ps.amp;
    Cy.mis.rate = ps.rate;
    Cy.mis.yaw_mode = 'alternating';
    if isfield(ps, 'mode') && ~isempty(ps.mode)
        Cy.mis.yaw_mode = ps.mode;
    end
end
end

function [emb, ob, post, x0, P0, same] = env_member(name, em, o, x, P, p, opt)
% Stage ENV estimator bank (analysis/PLAN_ENV.md, Section 4): configurations of the E0-std stack on
% the same sensor stream. post = what changes from detection on; same = equal to E0 up to detection.
emb = em;
ob = o;
post = '';
x0 = x;
P0 = P;
same = any(strcmp(name, {'std', 'ins', 'hold', 'kd', 'kdwin', 'kdbnd'}));
switch name
    case 'std'                      % A1: E0-std (PX4 EKF2-style drag fusion, fixed drag scale)
    case 'stdp'                     % ENV-D: A1 flown as a passive member from the start (not copied from
                                    % the main filter, which may be configured otherwise: opt.env.main)
    case 'ins'                      % A0: strapdown INS after the loss (ENV_INS_STEP, no drag aiding)
        post = 'ins';
        ob.q_ins = p.imu.acc.noise_density^2*em.dt;   % SOURCE: platform accelerometer noise density
    case 'hold'                     % A3: hold the last wind estimate after the loss
        post = 'hold';
    case 'kd'                       % ours: E0-kd (drag scale released at detection)
        post = 'kd';
    case 'kdall'                    % A4 (ENV1b): VDM-style in-flight parameter estimation, drag scale
        ob.keep(opt.e0_consider) = 1;   % estimated over the whole flight (Khaghani & Skaloud; Crocoll & Trommer)
        if any(strcmp(opt.env.bank, 'kdgm'))
            ob.gm_f = 1;            % ENV1c: also the kdgm component with the nominal gust model
        end
    case {'kdg025', 'kdg05', 'kdg2', 'kdg4'}
        % ENV1c: kdall with the gust model scaled: gust-state intensity and the coloured accelerometer-
        % model error (F1, proportional to the gust intensity, SK8_PX4_PARAMS e0x) x f; tau unchanged
        f = str2double(strrep(name(4:end), '0', '0.'));   % kdg025 -> 0.25, kdg05 -> 0.5, kdg2 -> 2, kdg4 -> 4
        emb.gust_sigma = em.gust_sigma*f;
        [~, s_g] = gauss_markov_coeffs(em.dt, em.gust_tau, emb.gust_sigma);
        emb.Qd(15:16, 15:16) = s_g^2*eye(2);
        a = opt.e0_aug;
        a.ea_sigma = a.ea_sigma*f;
        ob = wps_ekf_consts_aug(emb, struct('qc', 0, 'mag3', false), a);
        ob.keep = o.keep;
        ob.keep(opt.e0_consider) = 1;
        ob.gm_f = f;
    case {'kdtau', 'kdng'}
        % ENV-F diagnosis: kdall with the gust correlation time set to the truth turbulence's Taylor time
        % constant L / V (kdtau; ORACLE: a truth parameter of the synthetic turbulence, not a truth state;
        % synthetic winds only), or with no gust state (kdng: states held at zero with no covariance)
        if strcmp(name, 'kdtau')
            assert(isfield(opt, 'tau_truth') && isfinite(opt.tau_truth), 'wpn_simulate:env', ...
                'kdtau: synthetic truth turbulence only (opt.wind_spec)');
            emb.gust_tau = opt.tau_truth;
            [emb.gust_a, s_g] = gauss_markov_coeffs(em.dt, emb.gust_tau, emb.gust_sigma);
            emb.Qd(15:16, 15:16) = s_g^2*eye(2);
            ob = wps_ekf_consts_aug(emb, struct('qc', 0, 'mag3', false), opt.e0_aug);
            ob.keep = o.keep;
        else
            ob.keep(15:16) = 0;
            ob.Qd(15:16, :) = 0;
            ob.Qd(:, 15:16) = 0;
            x0(15:16) = 0;
            P0(15:16, :) = 0;
            P0(:, 15:16) = 0;
        end
        ob.keep(opt.e0_consider) = 1;
    case {'khg025', 'khg05', 'khg1', 'khg2', 'khg4'}
        % ENV-G: E0 (drag scale held as a consider state at the airframe value) with the gust-state
        % intensity x f (kdg025 ... as ENV1c, but the drag scale is NOT estimated); flown from the start,
        % innovation log-likelihood summed up to detection for the khgm weights
        f = str2double(strrep(name(4:end), '0', '0.'));   % khg025 -> 0.25, khg05 -> 0.5, khg1 -> 1, ...
        emb.gust_sigma = em.gust_sigma*f;
        [~, s_g] = gauss_markov_coeffs(em.dt, em.gust_tau, emb.gust_sigma);
        emb.Qd(15:16, 15:16) = s_g^2*eye(2);
        a = opt.e0_aug;
        a.ea_sigma = a.ea_sigma*f;
        ob = wps_ekf_consts_aug(emb, struct('qc', 0, 'mag3', false), a);
        ob.keep = o.keep;           % E0's mask: the drag scale held
        ob.gm_f = f;
    case 'khgm'                     % ENV-G (candidate): mixture of the khg* components, weights from the
        post = 'mix';               % GNSS-phase likelihood, frozen at detection (ENV_MIX)
    case 'kdgm'                     % ENV1c (ours, A): mixture of the gust-model components, weights
        post = 'mix';               % from the GNSS-phase likelihood, frozen at detection (ENV_MIX)
    case {'e1g', 'e1h', 'e1hg', 'e1hn', 'e1hr', 'e1hd', 'e1hdc', 'e1he', 'e1hdo_d', 'e1hdo_dwb', 'e1hdo_dg', 'e1i', 'e1j', 'e1k', 'e1ho_d', 'e1ho_w', 'e1ho_n', 'e1ho_a', 'e1ho_dw', 'e1ho_dwb', 'e1hqw3', 'e1hqw10', 'e1hqv3', 'e1hqv10', 'e1hqwv3', 'e2', 'e2d', 'e2o', 'e2oi', 'e2of', 'e2od', 'e2ow', 'e2s', 'e2r', 'e2m', 'e2c', 'e2cf', 'e2oy', 'e2k1', 'e2k4', 'e2k8', 'e2b1', 'e2b2', 'e2b8', 'e2bc', 'e2cm', 'e2cm20', 'e2c60', 'e2cmw', 'e0cm'}   % stage E1a (E1_gates.md, ours): E0-std (drag scale from calibration, held as
                                    % a consider state, as PX4 EKF2_BCOEF; user 2026-11-13) + gust intensity
                                    % measured online with the GNSS velocity and its own air velocity (block 2,
                                    % E1G_POST) + its own accelerometer white-noise estimate in the measurement
                                    % noise (requirement 5, E1G_PRE)
        assert(isfield(opt, 'gnss_vel') && opt.gnss_vel && isfield(opt.env, 'e1') && ~isempty(opt.env.e1), ...
            'wpn_simulate:env', 'e1g needs opt.gnss_vel and opt.env.e1 (E1G_PARAMS)');
        ob.e1 = opt.env.e1;
        ob.e1.a_n = exp(-em.dt/ob.e1.tau_n);
        ob.e1.s_nom2 = ob.e1.acc_nd^2/em.dt;   % nominal per-sample white variance (datasheet)
        if any(strcmp(name, {'e1h', 'e1i'}))
            ob.e1.wfit = true;      % stage O2: E1h = E1g with the gust sigma AND tau measured (E1H_WIND)
        end
        if strcmp(name, 'e1k')
            % stage V3: E1k = E1h with the accelerometer fused at the block rate with its block-mean variance
            assert(~ob.mag3, 'wpn_simulate:env', 'e1k needs the heading magnetometer');
            ob.e1.wfit = true;
            ob.e1.noise_est = 'blkf';
            ob.e1.n_blk = em.gnss_every;
            ob.e1.a_blk = exp(-ob.e1.n_blk*em.dt/ob.e1.tau_n);
        end
        if strcmp(name, 'e1j')
            ob.e1.wfit = true;      % stage V2: E1j = E1h with the block second-difference noise estimate
            ob.e1.noise_est = 'blk2';
            ob.e1.n_blk = em.gnss_every;
            ob.e1.a_blk = exp(-ob.e1.n_blk*em.dt/ob.e1.tau_n);
        end
        if strcmp(name, 'e1hg')
            % stage AB (ablation, analysis/staged/env/AB_criteria.md): E1h WITHOUT its gust measurement (sigma, tau
            % stay nominal, as the competitors'); everything else E1h's
            ob.e1.wfit = true;
            ob.e1.gust_update = false;
        end
        if strcmp(name, 'e1hr')
            % stage RH (analysis/staged/env/RH_criteria.md): E1h + rehearsed outages in the GNSS phase that choose
            % the gust model it flies on after the loss (REH_STEP); up to the loss it is E1h exactly
            ob.e1.wfit = true;
            ob.e1.reh_on = true;
        end
        if strcmp(name, 'e1hd')
            % stage RD (analysis/staged/env/RD_criteria.md): E1hr + the drift learned in its rehearsals removed from
            % its position estimate after the loss (REH_CHOOSE, REH_DRIFT)
            ob.e1.wfit = true;
            ob.e1.reh_on = true;
            ob.e1.reh_drift = true;
        end
        if strcmp(name, 'e1hdc')
            % stage NM (analysis/staged/env/NM_criteria.md): E1hd whose rehearsals are flown CLOSED LOOP: while a
            % rehearsal runs, the vehicle is flown by its first clone (the member's own gust model, no GNSS); GNSS
            % only scores it. Only when it flies the vehicle (main); otherwise as E1hd
            ob.e1.wfit = true;
            ob.e1.reh_on = true;
            ob.e1.reh_drift = true;
            ob.e1.reh_cl = true;
        end
        if strcmp(name, 'e1he')
            % stage RE (analysis/staged/env/RE_criteria.md): E1hd with more rehearsal data from the same flight:
            % rehearsals every reh_every_e s (overlapping), each reh_chk_e long, the drift curve over the last
            % reh_nd_e; the predictive factor uses only rehearsals ended before the one predicted started
            ob.e1.wfit = true;
            ob.e1.reh_on = true;
            ob.e1.reh_drift = true;
            ob.e1.reh_every = ob.e1.reh_every_e;
            ob.e1.reh_chk = ob.e1.reh_chk_e;
            ob.e1.reh_nd = ob.e1.reh_nd_e;
        end
        if strcmp(name, 'e2o')
            % E2 v2 (S3b_criteria.md, after S3's G1 FAIL): E2 with its wind law identified from the OBSERVED wind (GNSS
            % velocity minus the drag-model air velocity per fix, E2_AIR_VELOCITY) instead of its own smoothed estimate
            ob.e1.e2 = true;
            ob.e1.e2_obs = true;
        end
        if any(strcmp(name, {'e2cf', 'e2oy'}))
            % stage YD (analysis/staged/env/YD_criteria.md; diagnosis): e2cf = E2 YC whose calibrated drag carries the floor
            % uncertainty (as O-drag), not the calibration's own; e2oy = E2 v2 exactly (its old calibration) flown on the
            % YC mission (the condition sets the mission, s3_cells('ycd')), to measure the mission's own effect
            ob.e1.e2 = true;
            ob.e1.e2_obs = true;
            if strcmp(name, 'e2cf')
                ob.e1.cal_method = 'sm';
                ob.e1.cal_sig_floor = true;
            end
        end
        if any(strcmp(name, {'e2b1', 'e2b2', 'e2b8'}))
            % stage BR (analysis/staged/env/BR_criteria.md): E2 YC with the claimed drag uncertainty 1 / 2 / 8 % (as KS)
            % and the accelerometer bias re-initialised from the calibration's own offset
            ob.e1.e2 = true;
            ob.e1.e2_obs = true;
            ob.e1.cal_method = 'sm';
            ob.e1.cal_sig_set = str2double(name(4:end))/100;
            ob.e1.cal_bias_reinit = true;
        end
        if any(strcmp(name, {'e2k1', 'e2k4', 'e2k8'}))
            % stage KS (analysis/staged/env/KS_criteria.md): E2 YC (as e2c / e2cf) whose calibrated drag carries a set
            % relative uncertainty, 1 / 4 / 8 %, instead of the calibration's own (e2c) or the 2 % floor (e2cf)
            ob.e1.e2 = true;
            ob.e1.e2_obs = true;
            ob.e1.cal_method = 'sm';
            ob.e1.cal_sig_set = str2double(name(4:end))/100;
        end
        if strcmp(name, 'e2c')
            % stage YC (analysis/staged/env/YC_criteria.md): E2 v2 whose drag calibration is fitted over the whole series
            % with a time-varying wind held by its own law (E1G_DRAGFIT_SM), on the YC calibration figure-eight (wider,
            % heading changes, all loops: set by the condition, s3_cells('e2c'))
            ob.e1.e2 = true;
            ob.e1.e2_obs = true;
            ob.e1.cal_method = 'sm';
        end
        if any(strcmp(name, {'e2cm', 'e2cm20', 'e2c60', 'e2cmw', 'e0cm'}))
            % stage RN revision 3 (analysis/staged/env/RN_criteria.md): E2 YC (its own claimed drag uncertainty, no set
            % value). e2cm / e2cm20: that uncertainty carried as accelerometer noise (stage KM, kd_meas 'inflate'), not
            % as a Schmidt consider state; e2c60: Schmidt, as e2c. The figure-eight half width is set by the condition
            % (s3_cells: e2cm and e2c60 60 m, e2cm20 20 m), so e2c / e2c60 / e2cm20 / e2cm are a 2 x 2 ablation
            ob.e1.e2 = true;
            ob.e1.e2_obs = true;
            ob.e1.cal_method = 'sm';
            if any(strcmp(name, {'e2cm', 'e2cm20', 'e2cmw', 'e0cm'}))
                ob.e1.kd_meas = 'inflate';
            end
            if strcmp(name, 'e0cm')
                % stage RN revision 4 (RN_criteria.md): ablation of ours = e2cm WITHOUT its mechanism: the same mission
                % (60 m figure-eight), calibration, claim and noise awareness; E2's law is identified (the calibration
                % uses it, as e2cm's) but the filter's wind slots stay nominal, as E0's
                ob.e1.e2_apply = false;
            end
            if strcmp(name, 'e2cmw')
                % stage CF revision 4 (CF_criteria.md; the user 2026-12-03: 60 m loops and one wind): e2cm with the
                % calibration's wind held as one unknown for the whole window, gusts as noise (CF variant V7)
                ob.e1.sm_blk = ob.e1.sm_blk_one;
            end
        end
        if strcmp(name, 'e2bc')
            % stage RN (analysis/staged/env/RN_criteria.md, revision 2): E2 YC (its own claimed drag uncertainty, no set
            % value) with the accelerometer bias re-initialised from the calibration's own offset (as e2b*)
            ob.e1.e2 = true;
            ob.e1.e2_obs = true;
            ob.e1.cal_method = 'sm';
            ob.e1.cal_bias_reinit = true;
        end
        if strcmp(name, 'e2m')
            % stage DM (analysis/staged/env/DM_criteria.md): E2 v2 whose drag calibration may also choose PX4's MIXED form
            % (linear + quadratic, EKF2_MCOEF + EKF2_BCOEF), by the same holdout rule (DC: the truth is 84-91 % linear at
            % 5-10 m/s while the 'LQ' choice took the quadratic form in 125 of 150 flights)
            ob.e1.e2 = true;
            ob.e1.e2_obs = true;
            ob.e1.forms = 'LQM';
        end
        if strcmp(name, 'e2r')
            % stage V4 (analysis/staged/env/V4_criteria.md): E2 v4 = E2 v3 (loss smoothing) plus RE-OBSERVATION: at every
            % law refit, the kept observed-wind samples are re-made with the current drag model (WL_diag.md, H-cal)
            ob.e1.e2 = true;
            ob.e1.e2_obs = true;
            ob.e1.e2_reobs = true;
            ob.e1.ls_on = true;
            ob.e1.ls_T = 10;            % [s] CHECK: as E2 v3 (V3_criteria.md)
        end
        if strcmp(name, 'e2s')
            % stage V3 (analysis/staged/env/V3_criteria.md): E2 v3 = E2 v2 plus LOSS SMOOTHING. While GNSS is there, its own
            % wind estimate (mean + gust slots) is kept at each fix for the last ls_T seconds; when a fix is missing (the
            % start of an outage, as the vehicle sees it) the wind is set to the mean of those estimates and the gust
            % slot to 0, the gust slot's covariance to its law's stationary variance (no correlation), and the mean
            % wind's variance is raised by the variance of the kept estimates. Uses no truth (TD.md: E2 v2's bad tail
            % is its noisy wind estimate at the loss)
            ob.e1.e2 = true;
            ob.e1.e2_obs = true;
            ob.e1.ls_on = true;
            ob.e1.ls_T = 10;            % [s] CHECK: window of the smoothing, as O-init's best predictor (OHR, OB)
        end
        if any(strcmp(name, {'e2od', 'e2ow'}))
            % stage OS (analysis/staged/env/OS_criteria.md): O-init split in its two parts, bound only (never an estimator).
            % e2od: only the truth drag law at the calibration. e2ow: only the wind (10 s low-pass, gust 0), bias and tilt
            % at the final-pass loss. Settings and floors as e2oi
            ob.e1.e2 = true;
            ob.e1.e2_obs = true;
            ob.e1.oracle = struct('drag', strcmp(name, 'e2od'), 'wind', strcmp(name, 'e2ow'), 'noise', false, ...
                'bias', strcmp(name, 'e2ow'), 'final', true, 'wfull', false);
            ob.e1.oracle_p0 = 1e-4;     % [m^2/s^2] NUMERIC: as e1ho_ (OHR)
            ob.e1.oracle_pt = 1e-8;     % [rad^2] NUMERIC: as e1ho_ (OHR)
            ob.e1.oracle_pb = 1e-6;     % [m^2/s^4] NUMERIC: as e1ho_ (OHR)
        end
        if any(strcmp(name, {'e2oi', 'e2of'}))
            % stage OB (analysis/staged/env/OB_criteria.md): E2 v2 with an ORACLE, for the performance bound only (never an
            % estimator). e2oi (O-init): the truth drag law at the calibration, and at the FINAL-PASS loss the wind (10 s
            % low-pass, gust 0), accelerometer bias and tilt set to the truth with the covariance they imply (as OHR's
            % e1ho_dwb, but at the outage the final pass belongs to); after it the filter dead-reckons on its own, with
            % no truth. e2of (O-full): e2oi plus the truth wind written into the filter at every step of that outage
            ob.e1.e2 = true;
            ob.e1.e2_obs = true;
            ob.e1.oracle = struct('drag', true, 'wind', true, 'noise', false, 'bias', true, 'final', true, ...
                'wfull', strcmp(name, 'e2of'));
            ob.e1.oracle_p0 = 1e-4;     % [m^2/s^2] NUMERIC: as e1ho_ (OHR)
            ob.e1.oracle_pt = 1e-8;     % [rad^2] NUMERIC: as e1ho_ (OHR)
            ob.e1.oracle_pb = 1e-6;     % [m^2/s^4] NUMERIC: as e1ho_ (OHR)
        end
        if strcmp(name, 'e2d')
            % S3 comparison only (logged, not judged; S3_criteria.md, added 2026-11-29): E2 PLUS E1hd's rehearsals in the
            % run-up and the drift learned in them removed after the loss (REH_CHOOSE / REH_DRIFT); the rehearsals keep
            % E2's own gust law (reh_fixed: no candidate choice), so the only addition is the drift correction
            ob.e1.e2 = true;
            ob.e1.reh_on = true;
            ob.e1.reh_drift = true;
            ob.e1.reh_fixed = true;
        end
        if strcmp(name, 'e2')
            % E2 (PLAN_v5; analysis/staged/env/S3_criteria.md): E1h's noise awareness (R from the accelerometer's own
            % white noise, E1G_PRE) and the shared drag calibration, with ONE wind mechanism: the wind law identified
            % in flight from its own wind estimates (E2_WIND_LAW: gust sigma, T and the mean wind's random walk q,
            % lags 1-300 s). No gust fit of E1h (wfit), no rehearsals, no drift correction
            ob.e1.e2 = true;
        end
        if strncmp(name, 'e1hq', 4)
            % stage RC (analysis/staged/env/RC_criteria.md; room check, not a method): E1h with the standard deviation
            % of its process noise on the mean wind (q_wbar, states 13:14) and / or the velocity (q_v, 3:4) scaled
            % by the factor in the name: e1hqw<f> wind, e1hqv<f> velocity, e1hqwv<f> both
            ob.e1.wfit = true;
            tk = regexp(name, '^e1hq(w?)(v?)(\d+)$', 'tokens', 'once');
            fq = str2double(tk{3});
            if ~isempty(tk{1})
                ob.Qd(13:14, 13:14) = ob.Qd(13:14, 13:14)*fq^2;
            end
            if ~isempty(tk{2})
                ob.Qd(3:4, 3:4) = ob.Qd(3:4, 3:4)*fq^2;
            end
            ob.e1.q_scale = [fq*~isempty(tk{1}) + isempty(tk{1}), fq*~isempty(tk{2}) + isempty(tk{2})];   % [wind, velocity] factors (kept in the member's settings)
        end
        if strcmp(name, 'e1hn')
            % stage AB: E1h WITHOUT its noise awareness (the accelerometer R stays nominal); everything else E1h's
            ob.e1.wfit = true;
            ob.e1.noise_adapt = false;
        end
        if strcmp(name, 'e1i')
            ob.e1.cal_method = 'fem';   % stage O4: E1i = E1h with the filter-error drag calibration
        end
        if strncmp(name, 'e1hdo_', 6)
            % stage CE2 (analysis/staged/env/CE2_criteria.md): E1hd with an ORACLE (headroom measurement only, never an
            % estimator). 'e1hdo_d': the truth drag law at the calibration time (rehearsals and drift learned with it).
            % 'e1hdo_dwb': drag, and at the loss the wind (10 s low-pass, gust 0), accelerometer bias and tilt set to
            % the truth with the covariance they imply (as OHR's e1ho_dwb); its learned drift correction is OFF (the
            % state it corrects is then known), its rehearsal choice of the gust model is kept
            ob.e1.wfit = true;
            ob.e1.reh_on = true;
            t = name(7:end);
            ob.e1.reh_drift = ~any(ismember('wb', t));
            ob.e1.oracle = struct('drag', any(t == 'd'), 'wind', any(t == 'w'), 'noise', false, 'bias', any(t == 'b'), ...
                'gust', any(t == 'g'));
            % stage CE3: 'g' = the gust model (sigma, tau) fitted to the TRUTH wind series (same structure-function
            % fit and window as E1h's measurement, ORACLE_GUST_FIT) replaces E1h's at each of its updates; the
            % rehearsal choice is then fixed to that model (REH_CHOOSE candidate 1)
            ob.e1.reh_fixed = any(t == 'g');
            ob.e1.oracle_p0 = 1e-4;     % [m^2/s^2] NUMERIC: as e1ho_ (OHR)
            ob.e1.oracle_pt = 1e-8;     % [rad^2] NUMERIC: as e1ho_ (OHR)
            ob.e1.oracle_pb = 1e-6;     % [m^2/s^4] NUMERIC: as e1ho_ (OHR)
        end
        if strncmp(name, 'e1ho_', 5)
            % stage OH: E1h with an ORACLE for the headroom measurement only (never an estimator): letters after
            % 'e1ho_': d = truth drag law, w = truth wind at the loss, n = truth accelerometer noise level, a = all
            ob.e1.wfit = true;
            t = name(6:end);
            ob.e1.oracle = struct('drag', any(ismember('da', t)), 'wind', any(ismember('wa', t)), ...
                'noise', any(ismember('na', t)), 'bias', any(ismember('ba', t)));
            assert(~ob.e1.oracle.bias || ob.e1.oracle.wind, 'wpn_simulate:env', 'the bias oracle comes with the wind oracle');
            ob.e1.oracle_p0 = 1e-4;     % [m^2/s^2] NUMERIC: variance floor of the known mean wind (wind oracle)
            ob.e1.oracle_pt = 1e-8;     % [rad^2] NUMERIC: variance floor of the known tilt (bias oracle)
            ob.e1.oracle_pb = 1e-6;     % [m^2/s^4] NUMERIC: variance floor of the known accelerometer bias (bias oracle)
        end
    case {'e0c', 'kdc', 'khc025', 'khc05', 'khc1', 'khc2', 'khc4', 'e0p', 'kdv', 'linc', 'crc', 'iaer', 'iaert', ...
            'iaeq', 'iaeqt', 'vb', 'vbt'}
        % stage G3b, the competitors as a PX4 user would set them up (decisions.md 2026-11-14): E0-std with
        % the same drag calibration as E1g (E1G_DRAGFIT on the figure-eight, as EKF2_BCOEF from a log) and
        % the same accelerometer noise awareness (E1G_PRE, as a tuned EKF2_ACC_NOISE); NO gust measurement
        % (the gust model stays nominal). e0c = E0+; kdc = kdall+ (drag scale estimated over the whole
        % flight, from the calibrated value); khc* = khgm+ components (gust-state intensity x f, drag scale
        % held, innovation log-likelihood summed up to detection; mixture 'khgc')
        assert(isfield(opt, 'gnss_vel') && opt.gnss_vel && isfield(opt.env, 'e1') && ~isempty(opt.env.e1), ...
            'wpn_simulate:env', '%s needs opt.gnss_vel and opt.env.e1 (E1G_PARAMS)', name);
        if strncmp(name, 'khc', 3)
            f = str2double(strrep(name(4:end), '0', '0.'));   % khc025 -> 0.25, ..., khc4 -> 4
            emb.gust_sigma = em.gust_sigma*f;
            [~, s_g] = gauss_markov_coeffs(em.dt, em.gust_tau, emb.gust_sigma);
            emb.Qd(15:16, 15:16) = s_g^2*eye(2);
            ob = wps_ekf_consts_aug(emb, struct('qc', 0, 'mag3', false), opt.e0_aug);
            ob.keep = o.keep;
            ob.gm_f = f;
        end
        if strcmp(name, 'kdc')
            ob.keep(opt.e0_consider) = 1;
        end
        ob.e1 = opt.env.e1;
        ob.e1.gust_update = false;
        if any(strcmp(name, {'e0p', 'kdv', 'linc', 'crc', 'iaer', 'iaert', 'iaeq', 'iaeqt', 'vb', 'vbt'}))
            % stage G3c / G3d: the competitors as their sources define them; noise and gust parameters at their
            % defaults (no noise awareness, no gust measurement). e0p = E0 as the PX4 manual says (drag
            % calibrated from a log, EKF2_BCOEF / MCOEF)
            ob.e1.noise_adapt = false;
        end
        if strcmp(name, 'kdv')
            % stage G3d: kdall as Khaghani & Skaloud, RAS 106 (2018) 152-164 (LIT_competitors.md): the drag
            % parameters are filter states, constant (no process noise), starting from the identified value
            % (here: the calibration, available at its time) with a 10 % (1 sigma) initial uncertainty,
            % estimated from then on, no bound, no delay beyond the availability of the prior
            ob.e1.kd_learn = true;
            ob.e1.kd_sig0 = ob.e1.kdv_sig0;
        end
        if strcmp(name, 'crc')
            % stage G3e: the quadrotor VDM of Crocoll, diss. KIT 2015, ch. 6 (LIT_competitors.md), recommended
            % "horizontal drag model": QUADRATIC drag k_fx, k_fy as constant states (no process noise), from
            % the earlier-flight value (here: the calibration, form forced quadratic, at its time) with
            % +/-30 % (3 sigma), estimated from then on, no bound; wind static + Gauss-Markov (E0's)
            ob.e1.forms = 'Q';
            ob.e1.kd_learn = true;
            ob.e1.kd_sig0 = ob.e1.crc_sig0;
        end
        if any(strcmp(name, {'iaer', 'iaert', 'iaeq', 'iaeqt', 'vb', 'vbt'}))
            % stage G3e: E0 as G3d (e0p) + a published noise-adaptive block (AKF_EKF_STEP; settings
            % AKF_PARAMS, opt.env.akf): IAE R only / Q only (Mohamed & Schwarz 1999) or VB-AKF (Sarkka &
            % Nummenmaa 2009); suffix 't': the source's epoch settings read as the same memory in seconds
            assert(isfield(opt.env, 'akf') && ~isempty(opt.env.akf) && ~ob.mag3, 'wpn_simulate:env', ...
                '%s needs opt.env.akf (AKF_PARAMS) and the heading magnetometer', name);
            s = opt.env.akf;
            tm = name(end) == 't';
            ge = em.gnss_every;
            ak = struct('mode', regexprep(name, 't$', ''), 'N_am', s.iae_N, 'N_g', s.iae_N, ...
                'N_q', ceil(s.iae_N/s.iae_n_src*sum(ob.keep ~= 0)), 'rho_am', s.vb_rho, 'rho_g', s.vb_rho, ...
                'n_iter', s.vb_n_iter, 'alpha0', s.vb_alpha0);
            if tm
                ak.N_am = round(s.iae_T/em.dt);
                ak.N_g = round(s.iae_T/(ge*em.dt));
                ak.N_q = ak.N_am;
                ak.rho_am = s.vb_rho^(em.dt/s.vb_dt_src);
                ak.rho_g = s.vb_rho^(ge*em.dt/s.vb_dt_src);
            end
            ob.akf = ak;
        end
        if strcmp(name, 'linc')
            % stage G3d: A2 as Abeywardena et al., IEEE RAM 20(4) 2013 / Leishman et al. 2014: a LINEAR drag
            % coefficient calibrated offline and held constant, no wind model (wind states held at zero)
            ob.e1.forms = 'L';
            ob.keep(13:16) = 0;
            ob.Qd(13:16, :) = 0;
            ob.Qd(:, 13:16) = 0;
            x0(13:16) = 0;
            P0(13:16, :) = 0;
            P0(:, 13:16) = 0;
        end
        ob.e1.a_n = exp(-em.dt/ob.e1.tau_n);
        ob.e1.s_nom2 = ob.e1.acc_nd^2/em.dt;
    case 'khgc'                     % stage G3b: khgm+ = mixture of the khc* components (as khgm)
        post = 'mix';
    case 'kdhold'                   % ENV-E: estimated while GNSS is available (as kdall), held from detection on
        ob.keep(opt.e0_consider) = 1;
        post = 'kdhold';
    case 'kdwin'                    % ENV1b: released at detection, held again after kdvar.T_win
        post = 'kdwin';
    case 'kdbnd'                    % ENV1b: released at detection, projected onto kdvar.bound
        post = 'kdbnd';
    case 'kdnis'                    % ENV1b: released only while the accelerometer NIS (EMA) > nis_ratio x
        post = 'kdnis';             % its value at detection (flown from the start to track the NIS)
    case 'kdnn'                     % ours + NN: E0-kd with the learned drag residual (ENV0b), whole flight
        post = 'kd';
        ob.nn = opt.env.nn;
    case 'cons15'                   % ablation: fixed conservative drag, D2 x 1.5 (C2)
        emb.drag.D2 = em.drag.D2*1.5;
        ob = wps_ekf_consts_aug(emb, struct('qc', 0, 'mag3', false), opt.e0_aug);
        ob.keep = o.keep;
    case 'lin'                      % A2: linear drag, still air (Leishman 2014, Abeywardena 2013 model)
        emb.drag.D1 = p.drag.linear_fit.D1(1:2, 1:2);   % SOURCE: CB Sec. IV-B linear fit
        emb.drag.D2 = zeros(2);
        ob = wps_ekf_consts_aug(emb, struct('qc', 0, 'mag3', false), opt.e0_aug);
        ob.keep = o.keep;
        ob.keep(13:16) = 0;         % no wind: states held at zero with no covariance
        ob.Qd(13:16, :) = 0;
        ob.Qd(:, 13:16) = 0;
        x0(13:16) = 0;
        P0(13:16, :) = 0;
        P0(:, 13:16) = 0;
    otherwise
        error('wpn_simulate:env', 'Unknown bank member %s.', name);
end
end

function E = reh_step(E, x, P, emn, gyro, acc, mag, zg, k, k_loss, dt, ge, hold)
% Stage RH (analysis/staged/env/RH_criteria.md): rehearsed GNSS outages of an E1h member in the GNSS phase.
%   Every g.reh_every s from g.reh_t0 on (at a GNSS fix step), the member's state (x, P after this step) and its
%   filter state E are copied once per candidate gust model (REH_CANDS): every clone starts from the SAME state;
%   only its gust model differs. A clone is then stepped exactly as the member would be after a loss, with its
%   own accelerometer-noise estimate (E1G_PRE) and NO GNSS (the step never receives zg; no gust measurement, no
%   calibration). At the checkpoints g.reh_chk s after its start (GNSS fix steps), its position is compared with
%   the GNSS fix (the measurement, never the truth): score log(max(|p_clone - z_gnss|, g.reh_efloor)). Only a
%   rehearsal whose last checkpoint is reached before the loss is counted (rs: per candidate, the sum of its
%   mean checkpoint score; rn: the number of rehearsals); one still running at the loss is discarded. Nothing
%   here changes x, P or the member's own filter state. hold (stage M8): no new rehearsal starts (the vehicle's own
%   flight plan: rehearsals are of straight flight); one already running goes on; the next starts when hold ends.
g = E.g;
if nargin < 13
    hold = false;
end
if k >= k_loss
    return;
end
keep = true(1, numel(E.rh));
for r = 1:numel(E.rh)
    R = E.rh(r);
    for c = 1:numel(R.x)
        [R.e{c}, obR] = e1g_pre(R.e{c}, acc);
        [R.x{c}, R.P{c}] = wps_ekf_step_aug(R.x{c}, R.P{c}, gyro, acc, mag, [], R.e{c}.em, obR);   % no GNSS
    end
    j = find(R.kc == k, 1);
    if ~isempty(j) && ~isempty(zg)
        for c = 1:numel(R.x)
            R.sc(c, j) = log(max(norm(R.x{c}(1:2) - zg), g.reh_efloor));   % GNSS for the score only
            R.ev(c, :, j) = (R.x{c}(1:2) - zg).';   % its error vector (logged; never fed back)
        end
    end
    if k >= R.kc(end)
        if all(isfinite(R.sc(:)))
            if isempty(E.rs)
                E.rs = zeros(1, size(R.sc, 1));
            end
            E.rs = E.rs + mean(R.sc, 2).';
            E.rn = E.rn + 1;
            lg = struct('t0', R.t0, 'psi0', R.psi0, 'ev', R.ev);   % log: start time, heading, error vectors
            if isempty(E.rlog)
                E.rlog = lg;
            else
                E.rlog(end + 1) = lg;
            end
        end
        keep(r) = false;
    end
    E.rh(r) = R;
end
E.rh = E.rh(keep);
if isnan(E.rnext)
    E.rnext = ge*ceil(g.reh_t0/dt/ge);   % first start: the first fix step at or after reh_t0
end
if k >= E.rnext && mod(k, ge) == 0 && ~hold
    E.rnext = k + round(g.reh_every/dt);
    L = reh_cands(E, emn);
    Eb = E;
    Eb.rh = [];
    Eb.T = zeros(1, 0);             % buffers of the gust measurement and calibration: not used by a clone
    Eb.U = zeros(2, 0);
    Eb.A = zeros(2, 0);
    Eb.Uc = zeros(2, 0);
    Eb.Wc = zeros(2, 0);
    Eb.Pc = zeros(1, 0);
    Eb.Ac = zeros(2, 0);
    Eb.Tc = zeros(1, 0);
    Eb.rlog = [];
    Eb.Wt = zeros(2, 0);
    Eb.Wtt = zeros(1, 0);
    R = struct('x', {cell(1, size(L, 1))}, 'P', {cell(1, size(L, 1))}, 'e', {cell(1, size(L, 1))}, ...
        'kc', k + round(g.reh_chk/dt), 'sc', NaN(size(L, 1), numel(g.reh_chk)), ...
        'ev', NaN(size(L, 1), 2, numel(g.reh_chk)), 't0', k*dt, 'psi0', x(7));
    for c = 1:size(L, 1)
        R.x{c} = x;
        R.P{c} = P;
        if c == 1
            R.e{c} = Eb;            % the member's own (measured) gust model, unchanged
        else
            R.e{c} = reh_gust(Eb, L(c, 1), L(c, 2), dt);
        end
    end
    if isempty(E.rh)
        E.rh = R;
    else
        E.rh(end + 1) = R;
    end
end
end

function [sig, T] = oracle_gust_fit(tj, W, g)
% Stage CE3 ORACLE (never an estimator): the Gauss-Markov gust model fitted to the TRUTH wind series W (2 x n, NED,
% at the fix times tj of E1h's gust window) by E1H_WIND's structure-function fit (lags g.sf_lag_s up to the window /
% g.sf_nwin, D = sig^2 (1 - exp(-tau / T)) + s_n^2, T on g.sf_T, least squares relative to D).
sig = NaN;
T = NaN;
n = numel(tj);
if n < g.n_min
    return;
end
h = median(diff(tj));
L = unique(round(g.sf_lag_s/h));
L = L(L >= 1 & L*h <= (tj(end) - tj(1))/g.sf_nwin);
if numel(L) < 3
    return;
end
D = zeros(numel(L), 1);
tau = zeros(numel(L), 1);
for i = 1:numel(L)
    l = L(i);
    dt_l = tj(1 + l:end) - tj(1:end - l);
    k = abs(dt_l - l*h) < h/2;
    d = W(:, 1 + l:end) - W(:, 1:end - l);
    d = d(:, k);
    D(i) = mean(d(:).^2)/2;
    tau(i) = l*h;
end
best = Inf;
cb = [NaN; NaN];
for Tg = g.sf_T
    A = [1 - exp(-tau/Tg), ones(numel(tau), 1)]./D;
    c = A\ones(numel(tau), 1);
    if any(c < 0)
        c1 = [max((A(:, 1).'*ones(numel(tau), 1))/(A(:, 1).'*A(:, 1)), 0); 0];
        c2 = [0; max((A(:, 2).'*ones(numel(tau), 1))/(A(:, 2).'*A(:, 2)), 0)];
        if norm(A*c1 - 1) <= norm(A*c2 - 1)
            c = c1;
        else
            c = c2;
        end
    end
    r = norm(A*c - 1);
    if r < best
        best = r;
        cb = c;
        T = Tg;
    end
end
sig = sqrt(cb(1));
end

function L = reh_cands(E, emn)
% Stage RH candidate gust models [sigma, tau], fixed in RH_criteria.md: 1 the member's measured model (E1h's),
% 2 the geometric middle of measured and nominal, 3 the nominal (the competitors'), 4 the nominal intensity x
% g.reh_big. Before the first measurement the measured model is the nominal.
g = E.g;
s0 = emn.gust_sigma;
t0 = emn.gust_tau;
if isfinite(E.s)
    sh = max(E.s, g.sig_floor);
else
    sh = s0;
end
th = E.em.gust_tau;
L = [sh, th; sqrt(sh*s0), sqrt(th*t0); s0, t0; g.reh_big*s0, t0];
end

function E = reh_gust(E, sig, tau, dt)
% Gust model (sigma, tau) applied to an E1h filter state exactly as E1G_POST applies a measurement.
[E.em.gust_a, s_g] = gauss_markov_coeffs(dt, tau, sig);
E.em.gust_tau = tau;
E.oc.Qd(15:16, 15:16) = s_g^2*eye(2);
E.oc.Phi0(15:16, 15:16) = (1 - dt/tau)*eye(2);
end

function [E, lg] = reh_choose(E, emn, dt)
% Stage RH, at the loss: the candidate with the lowest mean score over the completed rehearsals (candidate 1,
% E1h's own model, if none was completed or on a tie); its gust model is applied from the loss on. Clones
% still running are discarded.
L = reh_cands(E, emn);
c = 1;
if E.rn >= 1 && ~(isfield(E.g, 'reh_fixed') && E.g.reh_fixed)
    [~, c] = min(E.rs/E.rn);
end
if c > 1
    E = reh_gust(E, L(c, 1), L(c, 2), dt);
end
lg = struct('choice', c, 'rn', E.rn, 'score', E.rs/max(E.rn, 1), 'cands', L, 'rlog', E.rlog, 'vd', zeros(2, 3), ...
    'dcurve', zeros(2, 4), 'shrink', NaN, 'nd', 0);
if isfield(E.g, 'reh_drift') && E.g.reh_drift
    [E.vd, lg.dcurve, lg.shrink, lg.nd, E.vq] = reh_drift(E.rlog, c, E.g, E.real);
    lg.vd = E.vd;
    lg.vq = E.vq;
    lg.n_real = numel(E.real);
end
E.rh = [];
E.rc = c;
E.cum = [0; 0];
end

function [vd, D, f, n, vq] = reh_drift(rl, c, g, real)
% Stage RD (analysis/staged/env/RD_criteria.md, revised after the pilot): the systematic drift learned in the
%   rehearsals, as a CURVE. Each completed rehearsal gives the chosen candidate c's error vectors (clone - GNSS fix,
%   NED) at the checkpoints g.reh_chk (0 at its start). The mean curve D over the last g.reh_nd rehearsals is
%   scaled by a PREDICTIVE factor f: every rehearsal i >= 2 is predicted by the mean curve m_i of up to g.reh_nd
%   earlier ones that ENDED before it started (no shared data; with back-to-back rehearsals that is every earlier
%   one; no GNSS in any of them), f = sum_i <v_i, m_i> / sum_i |m_i|^2 over all points, clipped to [0, 1]
%   (the least-squares weight with which earlier rehearsals predicted the next one); f = 0 with fewer than 3
%   rehearsals. Output: D (2 x (1 + checkpoints), f-scaled, from 0) and vd, its rate on each checkpoint segment.
%   Stage MR: real (optional) = the real outages so far (time since its start tau, start time, drift without the
%   correction v, the candidate flown c); each is one more predicted sample in f, by the mean curve (of its own
%   candidate) of the rehearsals that ended before it began, at its tau (the curve continued at its last rate), with
%   the weight of one rehearsal (numel(reh_chk) points). vq: the rate per segment of the growth of f^2 x the
%   rehearsals' variance about D (per axis), for the position covariance.
if nargin < 4
    real = [];
end
nk = numel(g.reh_chk);
vq = zeros(1, nk);
vd = zeros(2, nk);
D = zeros(2, nk + 1);
f = 0;
n = numel(rl);
if n < 3
    return;
end
V = zeros(2, nk + 1, n);
for i = 1:n
    V(:, 2:end, i) = squeeze(rl(i).ev(c, :, :));
end
T = g.reh_chk(end);
tc = [0, g.reh_chk];
t0 = [rl.t0];
num = 0;
den = 0;
for i = 2:n
    J = find(t0(1:i - 1) + T <= t0(i) + 1e-9);   % ended before rehearsal i started: no shared data
    if isempty(J)
        continue;
    end
    J = J(max(1, numel(J) - g.reh_nd + 1):end);
    m = mean(V(:, :, J), 3);
    num = num + sum(sum(V(:, :, i).*m));
    den = den + sum(sum(m.^2));
end
for r = 1:numel(real)
    J = find(t0 + T <= real(r).t_start + 1e-9);
    if isempty(J) || real(r).tau <= 0
        continue;
    end
    J = J(max(1, numel(J) - g.reh_nd + 1):end);
    Vr = zeros(2, nk + 1, numel(J));
    for i = 1:numel(J)
        Vr(:, 2:end, i) = squeeze(rl(J(i)).ev(real(r).c, :, :));
    end
    m = mean(Vr, 3);
    if real(r).tau <= T
        mt = [interp1(tc, m(1, :), real(r).tau); interp1(tc, m(2, :), real(r).tau)];
    else
        mt = m(:, end) + (m(:, end) - m(:, end - 1))/(tc(end) - tc(end - 1))*(real(r).tau - T);
    end
    num = num + nk*(real(r).v.'*mt);
    den = den + nk*(mt.'*mt);
end
if den > 0
    f = min(max(num/den, 0), 1);
end
u = max(1, n - g.reh_nd + 1):n;
D = f*mean(V(:, :, u), 3);
vd = diff(D, 1, 2)./repmat(diff(tc), 2, 1);
if numel(u) >= 2
    s2 = zeros(1, nk + 1);
    for j = 2:nk + 1
        s2(j) = f^2*mean(var(squeeze(V(:, j, u)), 0, 2));   % per-axis variance about the mean curve
    end
    vq = diff(s2)./diff(tc);
end
end

function a = akf_snap(A)
% Stage G3e: the adapted noise of an AKF_EKF_STEP block (no buffers): diagonal R of the accelerometer /
% heading rows and of the GNSS, or the diagonal Q.
a = struct('mode', A.mode, 'R_am', [], 'R_g', [], 'Q', []);
switch A.mode
    case 'iaer'
        a.R_am = A.am.R;
        a.R_g = A.g.R;
        a.n = [A.am.n; A.g.n];
    case 'iaeq'
        a.Q = A.q.s/A.q.N;
        a.n = A.q.n;
    case 'vb'
        a.R_am = A.am.be./A.am.al;
        a.R_g = A.g.be./A.g.al;
end
end

function x = env_mix_mean(S, C, k)
% Stage ENV-G: mean of the khgm mixture (as ENV_MIX, mean only) for the controller.
ig = find([C.bank.gm]);
if k <= C.k_det
    L = [S.bank(ig).ll].';
    w = exp(L - max(L));
    w = w/sum(w);
else
    w = S.env.wgm;
end
x = zeros(size(S.bank(ig(1)).x));
for j = 1:numel(ig)
    x = x + w(j)*S.bank(ig(j)).x;
end
end

function S = env_mix(S, C, k)
% Stage ENV1c: kdgm = Gaussian mixture of the gust-model components. Weights: the softmax of the summed
% innovation log-likelihoods (frozen at detection; before it, the running sums). Mean and covariance of
% the mixture (moment matched).
ig = find([C.bank.gm]);
im = find([C.bank.mix], 1);
if k <= C.k_det
    L = [S.bank(ig).ll].';
    w = exp(L - max(L));
    w = w/sum(w);
else
    w = S.env.wgm;
end
x = zeros(size(S.bank(ig(1)).x));
for j = 1:numel(ig)
    x = x + w(j)*S.bank(ig(j)).x;
end
P = zeros(size(S.bank(ig(1)).P));
for j = 1:numel(ig)
    d = S.bank(ig(j)).x - x;
    P = P + w(j)*(S.bank(ig(j)).P + d*d.');
end
S.bank(im).x = x;
S.bank(im).P = P;
end

function o = env_post(o, post, C, t_rel, gate)
% Stage ENV: the bank member's change from detection on; t_rel [s] since detection, gate (kdnis).
switch post
    case 'hold'
        o.keep(13:16) = 0;
    case 'kdhold'
        o.keep(C.kd_ix_env) = 0;
    case {'kd', 'kdbnd'}
        o.keep(C.kd_ix_env) = 1;
    case 'kdwin'
        o.keep(C.kd_ix_env) = t_rel <= C.env.kdvar.T_win;
    case 'kdnis'
        o.keep(C.kd_ix_env) = gate;
end
end

function [B, wide] = f8_adapt(B, C, a, nl)
% Stage CF, method 2 (analysis/staged/env/CF_criteria.md, revision 2; the user 2026-12-02 "để nó tự ước lượng và chọn
% cỡ vòng"): after loop nl the flyer runs its own drag calibration on its data so far (E1G_DRAGFIT_SM, as at the end
% of the window; its own estimates only, no truth) and widens the next loop only while the wider loop adds more than
% data: the claim s_n (larger axis sig_rel) must fall below s_(n-1) sqrt(N_(n-1) / N_n), the fall that more samples
% alone would give. Stops at a claim at the floor, a failed fit or the widest loop a.max. a: struct(grow, max,
% max_loops). Logs B.mis.f8_amps, f8_claim, f8_n; the main flyer's e1 carries them as f8_log (E1G_POST logs it).
E = B.bank(C.main_bank).e1;
g = E.g;
cl = e1g_dragfit_sm(E.Uc, E.Pc, E.Ac, g, E.e2_law, E.Tc, mean(E.Wc, 2), sqrt(max(E.dn, g.s_nom2)/C.em.gnss_every));
s = Inf;
if cl.ok
    s = max(cl.sig_rel);
end
n = size(E.Uc, 2);
B.mis.f8_claim(nl) = s;
B.mis.f8_n(nl) = n;
A = B.mis.f8_amps(nl);
wide = cl.ok && s > g.sig_floor_rel && A < a.max;
if nl > 1
    wide = wide && s < B.mis.f8_claim(nl - 1)*sqrt(B.mis.f8_n(nl - 1)/n);
end
if wide
    B.mis.f8_amps(nl + 1) = min(A*a.grow, a.max);
else
    B.mis.f8_amps(nl + 1) = A;
end
B.bank(C.main_bank).e1.f8_log = [B.mis.f8_amps(1:nl); B.mis.f8_claim; B.mis.f8_n];
end
