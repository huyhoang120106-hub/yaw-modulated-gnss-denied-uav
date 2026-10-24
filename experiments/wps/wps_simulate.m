function out = wps_simulate(p, w, s, seed, pols, ests, opt)
%WPS_SIMULATE One WP-S seed: random t_loss, several heading policies, E0 in the loop.
%   out = WPS_SIMULATE(p, w, s, seed, pols, ests, opt), p, w for one IMU level and
%   sigma_u (WPS_CELL), s = WPS_PARAMS, pols from WPS_POLICIES, ests a struct array
%   (name, qc, mag3, hold_c) of the estimators run on the data (WPS_ESTS), ests(1) =
%   E0 (qc 0, mag3 false, hold_c false), which flies the vehicle (P2D_CONTROLLER on its estimate). The others
%   run in lockstep on the same sensor data (= replay; none reads the truth,
%   CLAUDE.md rule 5).
%   Definitions in analysis/decision_criterion_wps.md:
%     draws   the order of WPR_SIMULATE for a flight of s.t_draw s, then t_loss
%             (uniform in s.t_loss_range, on the filter step), the azimuth of the
%             magnetic disturbance and the 3-axis magnetometer noise, then the
%             IMU-level draws of WPR_SIMULATE (w.lvl): every policy and level
%             shares t_loss and the noise of a seed
%     path    WPR_REFERENCE with the figure-eight heading held at psi0; heading
%             WPS_HEADING; the flight ends at t_loss + s.outage
%     loss    GNSS fixes for steps k < k_loss; t_det = the first GNSS epoch
%             >= t_loss
%     magnet  disturbance opt.delta: the field rotated by delta about the axis
%             perpendicular to it at azimuth alpha; heading channel psi + d_psi
%             (d_psi from the disturbed field) + noise; 3-axis channel
%             MAG3_BODY(theta, psi, disturbed field) + s.mag_sigma noise
%   Policies that share the flight up to some step are simulated once up to it and
%   branched there (the trunk flies P0); the result equals separate runs.
%   opt (optional): delta (default 0), t_loss and t_draw (tests), legacy (tests:
%   one run on the WPR_REFERENCE path of w, with p.outage.t_loss, as WPR_SIMULATE),
%   trunk (name of the policy the shared part flies; default P0; another trunk
%   only branches its landing variants).
%   Landing (Part E, analysis/decision_criterion_wps_E.md): a policy with pol.land
%   finite (WPS_POLICIES '<name>_L<s>') stops at t_l = t_loss + pol.land over
%   s.land_Ts (minimum jerk), stays s.land_dur on the ground (truth: position
%   fixed, zero velocity, tilt relaxing to the level ground with s.tau_contact,
%   specific force -g R' theta; estimators: WPS_EKF_STEP ground mode with the
%   zero-velocity update and leveling), takes off over w.T_ramp and continues the
%   delayed path; the heading is held from t_l to the end of the take-off, then
%   the post-loss sweeps resume phase-continuously. Full states at t_l and at
%   lift-off: x_true_land, est.(name).x_hat_land (23 x 2; NaN without landing; the
%   fields exist only when some policy of the call lands).
%   out: seed, t_loss, t_det, delta, alpha, d_psi, params, pol(i) with name, t
%   (s.log_tau after t_loss), x_true (2 x nt position), x_true_full (23 x numel
%   s.full_tau), est.(name) (x_hat, Ppp, P_diag over s.log_tau for the position;
%   x_hat_full, P_diag_full), cost, since, events (t_loss, t_det, yaw_triggers,
%   retrodiction).
if nargin < 7
    opt = struct();
end
if ~isfield(opt, 'delta')
    opt.delta = 0;
end
legacy = isfield(opt, 'legacy') && opt.legacy;
q = p.proto2d;
ix = wpr_index();
dt = p.sim.dt_filter;
nsub = q.n_sub;
t_draw = s.t_draw;
if isfield(opt, 't_draw')
    t_draw = opt.t_draw;
end
nkd = round(t_draw/dt);

% --- draws: WPR_SIMULATE order for nkd steps, then WP-S, then the IMU level -------
rs = rand_stream(seed);
u_imu = 2*stream_rand(rs, 30, 1) - 1;
u_drag = 2*stream_rand(rs, 2, 1) - 1;
u_gust = 2*stream_rand(rs, 2, 1) - 1;
z_init = stream_randn(rs, 9, 1);
C.Ngust = stream_randn(rs, 2, nkd*nsub);
C.Ngyro = stream_randn(rs, 3, nkd);
C.Nacc = stream_randn(rs, 2, nkd);
C.Nmag = stream_randn(rs, 1, nkd);
C.Nbeta = stream_randn(rs, 2, nkd);
C.Ngnss = stream_randn(rs, 2, nkd);
z_gm = stream_randn(rs, 3, 1);
C.Ngm = stream_randn(rs, 3, nkd);
u_loss = stream_rand(rs, 1, 1);
u_alpha = stream_rand(rs, 1, 1);
C.Nm3 = stream_randn(rs, 3, nkd);
has_lvl = isfield(w, 'lvl');
ie = imu_draw_errors(p.imu, u_imu);
ie.cg = w.g1.gyro_thermal*ie.cg;
bam = zeros(2, 1);
C.a_am = 0;
C.s_am = 0;
C.has_lvl = has_lvl;
if has_lvl
    L = w.lvl;
    z_am = stream_randn(rs, 2, 1);
    C.Nam = stream_randn(rs, 2, nkd);
    if L.turn_on_gauss
        zu = sqrt(2)*erfinv(u_imu(:));
        ie.ba0 = L.sig0_ba(:).*zu(1:3);
        ie.bg0 = L.sig0_bg*zu(16:18);
    end
    if ~L.scale
        ie.Sa = zeros(3);
        ie.Sg = zeros(3);
    end
    ie.ca = L.acc_thermal*ie.ca;
    [C.a_am, C.s_am] = gauss_markov_coeffs(dt, L.ba_gm_tau, sqrt(L.ba_gm_q*L.ba_gm_tau/2));
    bam = L.ba_gm_sig0*z_am;
end

% --- loss time and detection ---------------------------------------------------------
if legacy
    t_loss = p.outage.t_loss;
elseif isfield(opt, 't_loss')
    t_loss = opt.t_loss;
else
    t_loss = s.t_loss_range(1) + diff(s.t_loss_range)*u_loss;
end
k_loss = round(t_loss/dt);
t_loss = k_loss*dt;
nk = k_loss + round(s.outage/dt);
if legacy
    nk = round(q.t_end/dt);
end
if nk > nkd
    error('wps_simulate:draw', 'Flight of %d steps exceeds the %d drawn steps.', nk, nkd);
end
em = wpr_model(p, w, u_drag, u_gust);
ge = em.gnss_every;
k_det = ceil(k_loss/ge)*ge;
t_det = k_det*dt;

% --- magnetometer disturbance ---------------------------------------------------------
Bn = p.mag.B_ned(:);
alpha = 2*pi*u_alpha;
e1 = [0; 1; 0];
e2 = [Bn(2)*e1(3) - Bn(3)*e1(2); Bn(3)*e1(1) - Bn(1)*e1(3); Bn(1)*e1(2) - Bn(2)*e1(1)];
e2 = e2/norm(e2);
u = cos(alpha)*e1 + sin(alpha)*e2;
uxB = [u(2)*Bn(3) - u(3)*Bn(2); u(3)*Bn(1) - u(1)*Bn(3); u(1)*Bn(2) - u(2)*Bn(1)];
Bd = cos(opt.delta)*Bn + sin(opt.delta)*uxB;
d_psi = -atan2(Bd(2), Bd(1));
C.Bd = Bd;
C.d_psi = d_psi;

% --- context ---------------------------------------------------------------------------
tm = p2d_truth_model(p);
C.tm = tm;
C.em = em;
C.ie = ie;
C.q = q;
C.w = w;
C.dt = dt;
C.nsub = nsub;
C.k_loss = k_loss;
C.t_loss = t_loss;
C.t_det = t_det;
C.nk = nk;
C.legacy = legacy;
C.psi0 = q.psi0;
C.cm = struct('kp', q.ctrl.wn^2, 'kd', 2*q.ctrl.zeta*q.ctrl.wn, 'tau_tilt', q.ctrl.tau_tilt, ...
    'k_yaw', q.ctrl.k_yaw, 'tilt_max', q.ctrl.tilt_max);
C.s_gyro = p.imu.gyro.noise_density/sqrt(dt);
C.s_acc = p.imu.acc.noise_density/sqrt(dt);
C.s_mag = p.mag.heading_noise;
C.s_gnss = p.gnss.sigma_white;
C.s_m3 = s.mag_sigma;
[C.a_beta, C.s_beta] = gauss_markov_coeffs(dt, p.gnss.gm_tau, p.gnss.sigma_h);
[C.a_gm, C.s_gm] = gauss_markov_coeffs(dt, w.g1.bg_gm_tau, w.g1.bg_gm_sigma);
C.dT_end = p.imu.temp.dT;
C.duration = p.outage.duration;
C.wbar = tm.wbar;
C.kd_true = diag(tm.drag.D2)./diag(em.drag.D2);
C.s_true = ie.Sg(3, 3)/(1 + ie.Sg(3, 3));
C.c_true = ie.Sg(1:2, 3)/(1 + ie.Sg(3, 3));
C.n_log = round(1/dt);
C.ntau = numel(s.log_tau);
C.jfull = round(s.full_tau) + 1;
C.J_zz = s.J_zz;
C.mag3 = any([ests.mag3]);
C.land_Ts = s.land_Ts;
C.land_dur = s.land_dur;
C.land_Tr = w.T_ramp;
C.ec = exp(-dt/s.tau_contact);
C.V = w.V;
C.u = [cos(w.course); sin(w.course)];
C.ests = ests;
for e = 1:numel(ests)
    C.opts(e) = wps_ekf_consts(em, struct('qc', ests(e).qc, 'mag3', ests(e).mag3, 'Bn', Bn, ...
        'R_m3', s.mag_sigma^2*eye(3), 'h_eps', s.mag_eps, 'zupt_sigma', s.zupt_sigma));
end
% base path: the WP-R path with the figure-eight heading held at psi0 (no pre-sweep)
qb = q;
qb.traj.yaw_amp = 0;
wb = w;
if isfield(wb, 'pre_sweep_start')
    wb = rmfield(wb, 'pre_sweep_start');
end
C.qb = qb;
C.wb = wb;

% --- initial truth and estimators (as WPR_SIMULATE) -------------------------------------
S.k = 0;
wg = q.gust.sigma*z_init(1:2);
S.beta = p.gnss.sigma_h*z_init(3:4);
S.bgm = w.g1.bg_gm_sigma*z_gm;
if has_lvl
    S.bgm = w.lvl.bg_gm_sig0*z_gm;
end
S.bam = bam;
S.xt = [zeros(4, 1); p2d_trim_tilt(C.wbar + wg, q.psi0, tm); q.psi0; wg];
fd = p2d_drag(rot2d(q.psi0).'*(-C.wbar - wg), tm.drag);
f_body = [fd/tm.m; -tm.g*sqrt(1 + S.xt(5:6).'*S.xt(5:6))];
[~, acc0] = p2d_imu(zeros(3, 1), f_body, ie, 0, zeros(3, 1), C.s_acc*z_init(5:6));
mag0 = wrap_pi(q.psi0 + d_psi + C.s_mag*z_init(7));
gnss0 = S.xt(1:2) + S.beta + C.s_gnss*z_init(8:9);
[x0, P0] = wpr_init(acc0, mag0, gnss0, em);
for e = 1:numel(ests)
    P = P0;
    if ests(e).hold_c
        P(ix.c, :) = 0;
        P(:, ix.c) = 0;
    end
    S.x{e} = x0;
    S.P{e} = P;
end
S.log.x_true = zeros(2, C.ntau);
S.log.x_true_full = zeros(ix.n, numel(C.jfull));
C.has_land = isfield(pols, 'land') && any(isfinite([pols.land]));
for e = 1:numel(ests)
    S.log.est(e) = struct('x_hat', zeros(2, C.ntau), 'Ppp', zeros(2, 2, C.ntau), 'P_diag', zeros(2, C.ntau), ...
        'x_hat_full', zeros(ix.n, numel(C.jfull)), 'P_diag_full', zeros(ix.n, numel(C.jfull)));
end
if C.has_land
    S.log.x_true_land = NaN(ix.n, 2);
    for e = 1:numel(ests)
        S.log.est(e).x_hat_land = NaN(ix.n, 2);
    end
end
S.cost = struct('pre_T', 0, 'pre_rot', 0, 'pre_duty', 0, 'pre_dev2', 0, 'pre_E', 0, ...
    'post_T', 0, 'post_rot', 0, 'post_duty', 0, 'post_E', 0, 'r_prev', 0, 't_last', NaN);

% --- policies: trunk (P0) and branches -----------------------------------------------
P0pol = struct('name', 'P0', 'kind', 'P0', 'T', NaN, 'L', NaN, 'pre_rate', NaN, 'amp', s.yaw_amp, 'rate', s.yaw_rate, 'land', NaN);
if isfield(opt, 'trunk') && ~strcmp(opt.trunk, 'P0')
    P0pol = wps_policies(s, {opt.trunk});
end
np = numel(pols);
kdiv = zeros(1, np);
alias = zeros(1, np);
for i = 1:np
    [kdiv(i), alias(i)] = divergence(pols(i), pols, C, P0pol);
end
if legacy
    leg = pols(1);
    leg.kind = 'legacy';
    Sx = advance(S, nk, leg, C);
    out = header(seed, C, opt, alpha, ie, u_drag, u_gust, em);
    out.pol = finalize(Sx, pols(1), C);
    return;
end
res = cell(1, np);
br = find(isfinite(kdiv) & alias == 0);
[~, o] = sort(kdiv(br));
br = br(o);
snaps = cell(1, np);
T = S;
for i = br
    T = advance(T, kdiv(i) - 1, P0pol, C);
    snaps{i} = T;
end
i0 = find(strcmp({pols.name}, P0pol.name));
if ~isempty(i0)
    T = advance(T, nk, P0pol, C);
    for i = i0
        res{i} = finalize(T, pols(i), C);
    end
end
for i = br
    snaps{i} = advance(snaps{i}, nk, pols(i), C);
    res{i} = finalize(snaps{i}, pols(i), C);
    snaps{i} = [];
end
for i = find(alias > 0)
    r = res{alias(i)};
    r.name = pols(i).name;
    res{i} = r;
end
out = header(seed, C, opt, alpha, ie, u_drag, u_gust, em);
out.pol = [res{:}];
end

function out = header(seed, C, opt, alpha, ie, u_drag, u_gust, em)
out.seed = seed;
out.t_loss = C.t_loss;
out.t_det = C.t_det;
out.delta = opt.delta;
out.alpha = alpha;
out.d_psi = C.d_psi;
out.params = struct('imu', ie, 'u_drag', u_drag, 'u_gust', u_gust, 'D2_est', em.drag.D2);
end

function [kd, al] = divergence(pol, pols, C, trunk)
% First step whose reference may differ from the trunk's (earlier is safe), and
% the index of an identical policy already listed (P2 with no cycle before t_det = P1).
al = 0;
if isfield(pol, 'land') && isfinite(pol.land)
    if ~strcmp(trunk.kind, pol.kind) || ~isequaln([trunk.T, trunk.L, trunk.pre_rate], [pol.T, pol.L, pol.pre_rate])
        error('wps_simulate:trunk', 'Landing variant %s needs its base policy as the trunk.', pol.name);
    end
    kd = max(1, floor((C.t_loss + pol.land)/C.dt));
    return;
end
if strcmp(pol.name, trunk.name)
    kd = Inf;
    return;
end
if ~strcmp(trunk.kind, 'P0')
    error('wps_simulate:trunk', 'Only landing variants branch from a trunk other than P0.');
end
switch pol.kind
    case 'P0'
        kd = Inf;
        return;
    case 'P1'
        td = C.t_det;
    case 'P2'
        if pol.T >= C.t_det
            td = C.t_det;
            j = find(strcmp({pols.kind}, 'P1'), 1);
            if ~isempty(j)
                al = j;
            end
        else
            td = pol.T;
        end
    case 'P3'
        td = 0;
    case {'P4', 'H1'}
        td = min(C.t_loss - pol.L, C.t_det);
    otherwise
        error('wps_simulate:kind', 'Unknown policy kind ''%s''.', pol.kind);
end
kd = max(1, floor(td/C.dt));
end

function S = advance(S, k_end, pol, C)
% Steps S.k + 1 .. k_end with the heading policy pol.
dt = C.dt;
tm = C.tm;
em = C.em;
ie = C.ie;
ne = numel(C.ests);
ge = em.gnss_every;
land = isfield(pol, 'land') && isfinite(pol.land);
kl = Inf;
kg0 = Inf;
kg1 = -Inf;
kr = Inf;
if land
    tl = C.t_loss + pol.land;
    kl = round(tl/dt);
    kg0 = kl + round(C.land_Ts/dt);
    kg1 = kg0 + round(C.land_dur/dt);
    kr = kg1 + round(C.land_Tr/dt);
    tl = kl*dt;
    pb = wpr_reference(tl, C.qb, C.wb, Inf);
    pl = pb(1:2);
    [psi_h, r_h] = wps_heading(pol, tl, C.t_loss, C.t_det, C.psi0);
end
for k = S.k + 1:k_end
    t0 = (k - 1)*dt;
    t1 = k*dt;
    ground = k > kg0 && k <= kg1;
    if C.legacy
        ref = wpr_reference(t0, C.q, C.w, C.t_loss);
    elseif land && k > kl
        ref = land_ref(t0, kl, kg0, kg1, kr, pl, psi_h, r_h, pol, C);
    else
        ref = wpr_reference(t0, C.qb, C.wb, Inf);
        [ref(7), ref(8)] = wps_heading(pol, t0, C.t_loss, C.t_det, C.psi0);
    end
    S.cost = cost_step(S.cost, t0, ref, C);
    xh = S.x{1};
    emc = em;
    emc.drag.D2 = em.drag.D2*diag(xh(22:23));
    if ground
        % contact: position fixed, zero velocity, tilt relaxing to the level ground
        th = S.xt(5:6);
        thn = C.ec*th;
        R = rot2d(S.xt(7));
        b = R.'*(thn - th)/dt;
        w_cmd = [b(2); -b(1); 0];
        wgt = S.xt(8:9);
        ng = C.Ngust(:, (k - 1)*C.nsub + (1:C.nsub));
        for i = 1:C.nsub
            wgt = tm.gust_a*wgt + tm.gust_s*ng(:, i);
        end
        S.xt = [S.xt(1:2); 0; 0; thn; S.xt(7); wgt];
        f_body = [-tm.g*(R.'*thn); -tm.g];
    else
        w_cmd = p2d_controller(xh, ref, C.cm, emc);
        [S.xt, f_body] = p2d_truth_step(S.xt, w_cmd, C.wbar, tm, C.Ngust(:, (k - 1)*C.nsub + (1:C.nsub)));
    end
    dT = C.dT_end*min(max((t1 - C.t_loss)/C.duration, 0), 1);
    [gyro, acc] = p2d_imu(w_cmd, f_body, ie, dT, C.s_gyro*C.Ngyro(:, k), C.s_acc*C.Nacc(:, k));
    gyro = gyro + S.bgm;
    S.bgm = C.a_gm*S.bgm + C.s_gm*C.Ngm(:, k);
    if C.has_lvl
        acc = acc + S.bam;
        S.bam = C.a_am*S.bam + C.s_am*C.Nam(:, k);
    end
    S.beta = C.a_beta*S.beta + C.s_beta*C.Nbeta(:, k);
    mag = wrap_pi(S.xt(7) + C.d_psi + C.s_mag*C.Nmag(k));
    m3 = [];
    if C.mag3
        m3 = mag3_body(S.xt(5:6), S.xt(7), C.Bd) + C.s_m3*C.Nm3(:, k);
    end
    zg = [];
    if k < C.k_loss && mod(k, ge) == 0
        zg = S.xt(1:2) + S.beta + C.s_gnss*C.Ngnss(:, k);
    end
    for e = 1:ne
        if C.opts(e).mag3
            zm = m3;
        else
            zm = mag;
        end
        [S.x{e}, S.P{e}] = wps_ekf_step(S.x{e}, S.P{e}, gyro, acc, zm, zg, em, C.opts(e), ground);
    end
    S.k = k;
    if k == kl || k == kg1
        jl = 1 + (k == kg1);
        S.log.x_true_land(:, jl) = [S.xt(1:7); ie.ba0(1:2) + ie.ca(1:2)*dT + ie.Sa(1:2, :)*f_body + S.bam; ...
            ie.bg0 + ie.cg*dT + S.bgm; C.wbar; S.xt(8:9); S.beta; C.s_true; C.c_true; C.kd_true];
        for e = 1:ne
            S.log.est(e).x_hat_land(:, jl) = S.x{e};
        end
    end
    if k >= C.k_loss && mod(k - C.k_loss, C.n_log) == 0
        j = (k - C.k_loss)/C.n_log + 1;
        if j <= C.ntau
            xtp = [S.xt(1:7); ie.ba0(1:2) + ie.ca(1:2)*dT + ie.Sa(1:2, :)*f_body + S.bam; ...
                ie.bg0 + ie.cg*dT + S.bgm; C.wbar; S.xt(8:9); S.beta; C.s_true; C.c_true; C.kd_true];
            S.log.x_true(:, j) = xtp(1:2);
            jf = find(C.jfull == j);
            if ~isempty(jf)
                S.log.x_true_full(:, jf) = xtp;
            end
            for e = 1:ne
                x = S.x{e};
                P = S.P{e};
                S.log.est(e).x_hat(:, j) = x(1:2);
                S.log.est(e).Ppp(:, :, j) = P(1:2, 1:2);
                S.log.est(e).P_diag(:, j) = [P(1, 1); P(2, 2)];
                if ~isempty(jf)
                    S.log.est(e).x_hat_full(:, jf) = x;
                    S.log.est(e).P_diag_full(:, jf) = diag(P);
                end
            end
        end
    end
end
end

function ref = land_ref(t, kl, kg0, kg1, kr, pl, psi_h, r_h, pol, C)
% Reference with the landing (criterion E): stop, ground, take-off, delayed path.
dt = C.dt;
V = C.V;
Ts = C.land_Ts;
Tr = C.land_Tr;
tl = kl*dt;
tg0 = kg0*dt;
tg1 = kg1*dt;
tr = kr*dt;
if t < tg0
    tau = (t - tl)/Ts;
    [da, sa, aa] = ramp(tau, V, Ts);
    d = V*Ts*tau - da;
    sp = V - sa;
    ac = -aa;
elseif t < tg1
    d = V*Ts/2;
    sp = 0;
    ac = 0;
elseif t < tr
    [da, sa, aa] = ramp((t - tg1)/Tr, V, Tr);
    d = V*Ts/2 + da;
    sp = sa;
    ac = aa;
else
    d = V*Ts/2 + V*Tr/2 + V*(t - tr);
    sp = V;
    ac = 0;
end
ref = zeros(8, 1);
ref(1:2) = pl + d*C.u;
ref(3:4) = sp*C.u;
ref(5:6) = ac*C.u;
if t < tr || strcmp(pol.kind, 'P0')
    ref(7) = psi_h;
    ref(8) = 0;
else
    o = (psi_h - C.psi0)/pol.amp;
    if r_h < 0
        s0 = 2 - o;
    elseif o >= 0
        s0 = o;
    else
        s0 = 4 + o;
    end
    [ref(7), ref(8)] = yaw_policy('alternating', s0*pol.amp/pol.rate + t - tr, C.psi0, pol.amp, pol.rate);
end
end

function [d, sp, ac] = ramp(tau, V, T)
% Minimum-jerk speed-up from rest to V over T (as WPR_REFERENCE).
d = V*T*(2.5*tau^4 - 3*tau^5 + tau^6);
sp = V*(10*tau^3 - 15*tau^4 + 6*tau^5);
ac = V/T*(30*tau^2 - 60*tau^3 + 30*tau^4);
end

function c = cost_step(c, t0, ref, C)
% Heading-reference cost over one step (criterion: before / from t_det).
dt = C.dt;
r = ref(8);
if t0 < C.t_det
    c.pre_T = c.pre_T + dt;
    c.pre_rot = c.pre_rot + abs(r)*dt;
    c.pre_duty = c.pre_duty + (r ~= 0)*dt;
    c.pre_dev2 = c.pre_dev2 + wrap_pi(ref(7) - C.psi0)^2*dt;
    c.pre_E = c.pre_E + 0.5*C.J_zz*abs(r^2 - c.r_prev^2);
else
    c.post_T = c.post_T + dt;
    c.post_rot = c.post_rot + abs(r)*dt;
    c.post_duty = c.post_duty + (r ~= 0)*dt;
    c.post_E = c.post_E + 0.5*C.J_zz*abs(r^2 - c.r_prev^2);
end
if r ~= 0 && t0 < C.t_loss
    c.t_last = t0 + dt;
end
c.r_prev = r;
end

function r = finalize(S, pol, C)
% Logs and cost of one policy.
r.name = pol.name;
r.t = C.t_loss + (0:C.ntau - 1);
r.x_true = S.log.x_true;
r.x_true_full = S.log.x_true_full;
if C.has_land
    r.x_true_land = S.log.x_true_land;
end
for e = 1:numel(C.ests)
    r.est.(C.ests(e).name) = S.log.est(e);
end
c = S.cost;
hr = 3600;
r.cost = struct('duty', c.pre_duty/c.pre_T, 'rot_rev_h', c.pre_rot/(2*pi)/(c.pre_T/hr), ...
    'dev_rms_deg', sqrt(c.pre_dev2/c.pre_T)*180/pi, 'energy_J_h', c.pre_E/(c.pre_T/hr), 'pre_T', c.pre_T, ...
    'post_duty', c.post_duty/max(c.post_T, eps), 'post_rot_rev', c.post_rot/(2*pi), 'post_energy_J', c.post_E);
if isnan(c.t_last)
    r.since = NaN;
else
    r.since = max(0, C.t_loss - c.t_last);
end
trig = triggers(pol, C);
r.events = struct('t_loss', C.t_loss, 't_det', C.t_det, 'yaw_triggers', trig, 'retrodiction', []);
end

function trig = triggers(pol, C)
% Start times of the heading rotations before t_det, then t_det (sweeps after loss).
trig = [];
switch pol.kind
    case 'P2'
        trig = pol.T*(1:floor((C.t_det - 1e-9)/pol.T));
    case 'P3'
        trig = 0;
    case {'P4', 'H1'}
        trig = C.t_loss - pol.L;
end
if ~strcmp(pol.kind, 'P0')
    trig = [trig, C.t_det];
end
end
