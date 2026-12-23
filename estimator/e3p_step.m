function [x, P, s, info] = e3p_step(x, P, s, sens, em)
%E3P_STEP One 200 Hz call of e3p, the PX4 EKF2 v1.15.4-class filter (E0P_spec.md Sections 4-7, 14). The IMU is summed over two calls into
%   one 100 Hz delta angle / delta velocity; on the second call the filter runs one step: prediction, then the fusions in the
%   order of control.cpp:103-161: magnetometer, declination, GNSS velocity, GNSS position, drag, height (barometer bias filter or
%   barometer height, GNSS height), gravity. Sensor samples that arrive on the first call are kept for the step (no delay, no
%   output predictor, director Q-5).
%   [x, P, s, info] = E3P_STEP(x, P, s, sens, em): sens as P3N_SENSORS (gyro, acc, zb ([] or height), zg ([] or 3), zv ([] or 3), zm
%   ([] or 3, body frame, uT)). info: stepped, fused / rej (logical per source), tr (test ratio, NaN when not computed), S
%   (innovation variances), R, gps (GNSS flag), hgt_ref (1 GNSS, 2 baro), wind_on. Only sensor samples and em enter (no truth).
%   em.R_hd (flyer e0p_def_hd only): sens.head is fused as PX4's 3-2-1 yaw in place of the magnetometer and the declination, with the yaw Jacobian of
%   PX4 v1.14.3 (compute_yaw_321_innov_var_and_h, derivation.py:256-271: the full derivative of atan2(R21, R11)); v1.15.4 has H = 1 on the vertical only, which
%   fits a heading projected with the filter's own tilt, not a 3-2-1 yaw sample (L38, S78_criteria.md 19b). Gate and gain: yaw_fusion.cpp; reset
%   to the sample after no_aid_timeout_max without a fusion (ev_yaw_control.cpp); info.hd = innovation, test ratio, rejected, reset.
ix = em.ix;
nn = NaN;
info = struct('stepped', false, 'reset', false, 'gps', s.gps, 'hgt_ref', 1 + (s.t_fix >= em.hgt_timeout || ~s.gps), 'wind_on', s.wind_on, ...
    'fused', struct('mag', false, 'dec', false, 'vel', false, 'pos', false, 'hgt', false, 'baro', false, 'drag', false, 'grav', false), ...
    'rej', struct('mag', false, 'vel', false, 'pos', false, 'hgt', false, 'baro', false, 'drag', false, 'grav', false), ...
    'tr', struct('mag', nn, 'vel', nn, 'pos', nn, 'hgt', nn, 'baro', nn, 'drag', nn, 'grav', nn), ...
    'S', struct('mag', nn(ones(3, 1)), 'vel', nn(ones(3, 1)), 'pos', nn(ones(2, 1)), 'hgt', nn, 'bias', nn, 'drag', nn(ones(2, 1)), 'grav', nn(ones(3, 1))), ...
    'R', struct('vel', em.R_vel, 'pos', em.R_pos));
s.n = s.n + 1;
s.gsum = s.gsum + sens.gyro(:);
s.asum = s.asum + sens.acc(:);
s.nraw = s.nraw + 1;
s.om = sens.gyro(:) - x(ix.nbg);
% in-flight drag calibration (a flyer made with the collector only): data every raw sample, the coefficients once at the fit
if isfield(s, 'cal')
    zvc = NaN(3, 1);
    if ~isempty(sens.zv)
        zvc = sens.zv(:);
    end
    s.cal = e3p_cal(s.cal, 'step', sens.k, sens.t, sens.acc(1:2), zvc, quat2rot_hamilton(x(ix.nq)), x(ix.nw));
    if s.cal.new
        s.cal.new = false;
        [s.bcoef, s.mcoef, s.cal_used] = e3p_cal_map(s.cal.res, em.bcoef, em.mcoef, em);
    end
end
% samples kept for the step
use_hd = isfield(em, 'R_hd');
if use_hd
    s.hd.sc = s.hd.sc + [cos(sens.head); sin(sens.head)];     % mean direction of the raw heading samples of the step
elseif ~isempty(sens.zm)
    s.zm = sens.zm(:);
end
if ~isempty(sens.zg)
    s.zg = sens.zg(:);
    if ~isempty(sens.zv)
        s.zv = sens.zv(:);
    else
        s.zv = [];
    end
end
if ~isempty(sens.zb)
    s.zb = sens.zb;
end
% drag sample: the mean of drag_avg raw samples (estimator_interface.cpp:453-515)
s.dsum = s.dsum + sens.acc(1:2);
s.dn = s.dn + 1;
if s.dn >= em.drag_avg
    s.dacc = s.dsum/s.dn;
    s.dsum = zeros(2, 1);
    s.dn = 0;
    s.dready = true;
end
if s.nraw < em.sub
    return;
end
% ---- the 100 Hz step
dt = em.dt;
dang = s.gsum*em.dt_raw;
dvel = s.asum*em.dt_raw;
facc = s.asum/s.nraw;
s.gsum = zeros(3, 1);
s.asum = zeros(3, 1);
s.nraw = 0;
info.stepped = true;
[x, P] = e3p_pred(x, P, dang, dvel, dt, em);
if s.wind_on
    nsd = em.wind_nsd*(1 + em.wind_nsd_scale*abs(s.hr));
    P(ix.w, ix.w) = P(ix.w, ix.w) + nsd^2*dt*eye(2);
end
s.hr = s.hr + (x(ix.nv(3)) - s.hr)*dt/em.hr_tau;
% GNSS flag and height reference: from the time since the last fix received
% Start / restart (L19 fix, gps_control.cpp:66-70, 152-172): the quality checks latch once they have passed for
% EKF2_REQ_GPS_H of time (t_ok, counted in time and cleared only by a data gap, not between samples), and stay latched
% after stopGpsFusion (it zeroes the fail time, gps_control.cpp:440-447), so GNSS restarts at the first sample after it
% returns, resetting velocity and position to it.
have_g = ~isempty(s.zg);
s.t_pf = s.t_pf + dt;
s.t_vf = s.t_vf + dt;
if have_g
    s.t_fix = 0;
else
    s.t_fix = s.t_fix + dt;
end
if ~s.chk
    if s.t_fix < em.hgt_timeout
        s.t_ok = s.t_ok + dt;       % data flowing: healthy time grows between samples too
    else
        s.t_ok = 0;                 % a data gap clears the healthy time before the checks latch
    end
    s.chk = s.t_ok >= em.req_gps_h;
end
if have_g && ~s.gps && s.chk
    s.gps = true;
    [x, P] = gnss_reset(x, P, s, em, ix);
    s.t_pf = 0;
    s.t_vf = 0;
elseif ~have_g && s.gps && s.t_fix >= em.reset_timeout_max
    s.gps = false;                  % "GPS data stopped", gps_control.cpp:91-96
end
% (a sample is used only when it just arrived; clear after the step)
use_g = have_g && s.gps;
hgt_ref = 1 + (~s.gps || s.t_fix >= em.hgt_timeout);
info.gps = s.gps;
info.hgt_ref = hgt_ref;
% ---- 1 heading (e0p_def_hd only: PX4 fuseYaw, 3-2-1 yaw Jacobian of v1.14.3), else magnetometer (3 axes, gate on each axis, any failing rejects all) and the declination
if use_hd
    Rb = quat2rot_hamilton(x(ix.nq));          % yaw of the 321 sequence: the definition of the heading sample (P3N_SENSORS), as E3X_MEAS
    inn = atan2(Rb(2, 1), Rb(1, 1)) - atan2(s.hd.sc(2), s.hd.sc(1));
    inn = atan2(sin(inn), cos(inn));
    H = zeros(1, ix.n);
    b1 = Rb(:, 1);
    dn = b1(1)^2 + b1(2)^2;
    H(ix.th) = [-b1(1)*b1(3), -b1(2)*b1(3), dn]/dn;      % d yaw / d (earth-frame attitude error), as row 3 of E3X_MEAS
    [x, P, rj, tr] = e3p_upd(x, P, H, inn, em.R_hd, max(em.hdg_gate, 1), ix);
    s.hd.sc = [0; 0];
    s.hd.t = s.hd.t + dt;
    info.hd = struct('inn', inn, 'tr', tr, 'rej', rj, 'reset', false);
    if ~rj
        s.hd.t = 0;
        s.hd.n_fused = s.hd.n_fused + 1;
    else
        s.hd.n_rej = s.hd.n_rej + 1;
        if s.hd.t > em.no_aid_timeout_max     % resetQuatStateYaw (ekf_helper.cpp:697): the yaw takes the sample, its variance is decorrelated
            dz = zeros(ix.n, 1);
            dz(ix.th(3)) = -inn;
            x = e3p_inject(x, dz, ix);
            P(ix.th(3), :) = 0;
            P(:, ix.th(3)) = 0;
            P(ix.th(3), ix.th(3)) = em.R_hd;
            s.hd.t = 0;
            s.hd.n_reset = s.hd.n_reset + 1;
            s.hd.n_reset_g = s.hd.n_reset_g + double(s.gps);       % with GNSS on (gate of S78_criteria.md 19b)
            info.hd.reset = true;
        end
    end
end
if ~isempty(s.zm)
    obs = s.zm*em.gauss_per_uT;
    [h, H] = e3p_meas('mag', x, em);
    inn = h - obs;
    Si = zeros(3, 1);
    for i = 1:3
        Si(i) = H(i, :)*P*H(i, :).' + em.R_mag;
    end
    trm = inn.^2./(em.mag_gate^2*Si);
    info.S.mag = Si;
    info.tr.mag = max(trm);
    if any(trm > 1)
        info.rej.mag = true;
    else
        for i = 1:3
            [h, H] = e3p_meas('mag', x, em);
            [x, P] = e3p_upd(x, P, H(i, :), h(i) - obs(i), em.R_mag, Inf, ix);
        end
        info.fused.mag = true;
    end
    if ~s.gps
        mi = x(ix.nmi);
        Hd = zeros(1, ix.n);
        den = mi(1)^2 + mi(2)^2;
        Hd(ix.mi(1)) = -mi(2)/den;
        Hd(ix.mi(2)) = mi(1)/den;
        dd = atan2(mi(2), mi(1)) - em.decl;
        dd = atan2(sin(dd), cos(dd));
        [x, P] = e3p_upd(x, P, Hd, dd, em.R_dec, Inf, ix);
        info.fused.dec = true;
    end
    s.zm = [];
end
% ---- 2 GNSS velocity (3 axes, 5 sigma, any failing rejects all), 3 GNSS position (2 axes, 5 sigma)
if use_g && ~isempty(s.zv)
    inn = x(ix.nv) - s.zv;
    Si = zeros(3, 1);
    for i = 1:3
        Si(i) = P(ix.v(i), ix.v(i)) + em.R_vel(i);
    end
    trv = inn.^2./(em.gps_v_gate^2*Si);
    info.S.vel = Si;
    info.tr.vel = max(trv);
    if any(trv > 1)
        info.rej.vel = true;
    else
        for i = 1:3
            H = zeros(1, ix.n);
            H(ix.v(i)) = 1;
            [x, P] = e3p_upd(x, P, H, x(ix.nv(i)) - s.zv(i), em.R_vel(i), Inf, ix);
        end
        info.fused.vel = true;
        s.t_vf = 0;
    end
end
if use_g
    inn = x(ix.np(1:2)) - s.zg(1:2);
    Si = [P(ix.p(1), ix.p(1)); P(ix.p(2), ix.p(2))] + em.R_pos;
    trp = inn.^2./(em.gps_p_gate^2*Si);
    info.S.pos = Si;
    info.tr.pos = max(trp);
    if any(trp > 1)
        info.rej.pos = true;
    else
        for i = 1:2
            H = zeros(1, ix.n);
            H(ix.p(i)) = 1;
            [x, P] = e3p_upd(x, P, H, x(ix.np(i)) - s.zg(i), em.R_pos, Inf, ix);
        end
        info.fused.pos = true;
        s.t_pf = 0;
    end
    % fusion timeout (L19 fix, shouldResetGpsFusion, gps_control.cpp:118-145, 304-330): no horizontal GNSS fusion for
    % reset_timeout_max (both sources), or no position fusion for twice that, resets velocity and position to GNSS
    if (s.t_pf >= em.reset_timeout_max && s.t_vf >= em.reset_timeout_max) || s.t_pf >= 2*em.reset_timeout_max
        [x, P] = gnss_reset(x, P, s, em, ix);
        s.t_pf = 0;
        s.t_vf = 0;
        info.reset = true;
    end
end
% ---- 4 drag specific force (x then y, Jacobians at the state before the x update)
if em.drag_ctrl > 0 && s.dready
    if ~s.wind_on
        s.wind_on = true;
        x(ix.nw) = 0;
        P(ix.w, :) = 0;
        P(:, ix.w) = 0;
        P(ix.w, ix.w) = em.wind_sig0^2*eye(2);
    end
    emd = em;
    emd.bcoef = s.bcoef;
    emd.mcoef = s.mcoef;
    [h, H] = e3p_meas('drag', x, emd);
    meas = s.dacc - x(ix.nba(1:2));
    Sd = zeros(2, 1);
    Sd(1) = H(1, :)*P*H(1, :).' + em.R_drag;
    info.S.drag = Sd;
    for i = 1:2
        Si = H(i, :)*P*H(i, :).' + em.R_drag;
        if i == 1
            info.S.drag(1) = Si;
        else
            info.S.drag(2) = Si;
        end
        if Si < em.R_drag
            continue;
        end
        [x, P, rj, trd] = e3p_upd(x, P, H(i, :), h(i) - meas(i), em.R_drag, em.drag_gate, ix);
        info.tr.drag = max([info.tr.drag, trd]);
        info.rej.drag = info.rej.drag || rj;
        info.fused.drag = info.fused.drag || ~rj;
    end
    info.wind_on = s.wind_on;
    s.dready = false;
elseif s.dready
    s.dready = false;
end
% ---- 5 height: the barometer is a bias filter while GNSS is the height reference, else it fuses height; GNSS height fuses while the reference
if ~isempty(s.zb)
    if hgt_ref == 1
        s.Pb = min(s.Pb + em.bias_nsd^2*dt, max(em.bias_var_min, em.R_baro));
        m = s.zb + x(ix.np(3));
        Sb = s.Pb + em.R_baro + P(ix.p(3), ix.p(3));
        innb = m - s.bias;
        trb = innb^2/(em.bias_gate^2*Sb);
        info.S.bias = Sb;
        info.tr.baro = trb;
        if trb > 1
            info.rej.baro = true;
        else
            Kb = s.Pb/Sb;
            s.bias = s.bias + Kb*innb;
            s.Pb = max((1 - Kb)*s.Pb, 0);
        end
    else
        H = zeros(1, ix.n);
        H(ix.p(3)) = 1;
        Rb = em.R_baro + s.Pb;
        [x, P, rj, trb] = e3p_upd(x, P, H, x(ix.np(3)) + (s.zb - s.bias), Rb, em.baro_gate, ix);
        info.tr.baro = trb;
        info.rej.baro = rj;
        info.fused.baro = ~rj;
    end
    s.zb = [];
end
if use_g && hgt_ref == 1
    H = zeros(1, ix.n);
    H(ix.p(3)) = 1;
    [x, P, rj, trh, Sh] = e3p_upd(x, P, H, x(ix.np(3)) - s.zg(3), em.R_hgt, em.gps_p_gate, ix);
    info.tr.hgt = trh;
    info.S.hgt = Sh;
    info.rej.hgt = rj;
    info.fused.hgt = ~rj;
end
% ---- 6 gravity direction: only without horizontal aiding and with the accelerometer near 1 g
fb = facc - x(ix.nba);
ng = norm(fb)/em.g;
if em.grav_ctrl > 0 && ~s.gps && ng >= em.grav_lo && ng <= em.grav_hi
    obs = fb/norm(fb);
    for i = 1:3
        [h, H] = e3p_meas('grav', x, em);
        [x, P, rj, trg, Sg] = e3p_upd(x, P, H(i, :), h(i) - obs(i), em.R_grav, em.grav_gate, ix);
        info.S.grav(i) = Sg;
        info.tr.grav = max([info.tr.grav, trg]);
        info.rej.grav = info.rej.grav || rj;
        info.fused.grav = info.fused.grav || ~rj;
    end
end
% ---- state and variance limits (E0P_spec.md Section 3)
x(ix.nbg) = max(min(x(ix.nbg), em.gyr_b_lim), -em.gyr_b_lim);
x(ix.nba) = max(min(x(ix.nba), em.acc_b_lim), -em.acc_b_lim);
x(ix.nmi) = max(min(x(ix.nmi), em.mag_i_lim), -em.mag_i_lim);
x(ix.nmb) = max(min(x(ix.nmb), em.mag_b_lim), -em.mag_b_lim);
x(ix.nw) = max(min(x(ix.nw), em.wind_lim), -em.wind_lim);
P = e3p_limit(P, ix, em, s.wind_on);
s.zg = [];
s.zv = [];
end

function P = e3p_limit(P, ix, em, wind_on)
% variance limits on the diagonal (covariance.cpp:212-264)
sets = {ix.th, em.var_q; ix.v, em.var_vp; ix.p, em.var_vp; ix.bg, em.var_b; ix.ba, em.var_b; ix.mi, em.var_m; ix.mb, em.var_m};
if wind_on
    sets(end + 1, :) = {ix.w, em.var_w};
end
for k = 1:size(sets, 1)
    for i = sets{k, 1}
        P(i, i) = max(min(P(i, i), sets{k, 2}(2)), sets{k, 2}(1));
    end
end
end

function [x, P] = gnss_reset(x, P, s, em, ix)
% resetVelocityToGnss / resetHorizontalPositionToGnss (gps_control.cpp:288-302): the state to the sample, its covariance
% rows and columns cleared and set to the initial variances (as the start in this port)
x(ix.np) = s.zg;
if ~isempty(s.zv)
    x(ix.nv) = s.zv;
end
P(ix.p, :) = 0; P(:, ix.p) = 0; P(ix.v, :) = 0; P(:, ix.v) = 0;
P(ix.p, ix.p) = diag(em.P0.p);
P(ix.v, ix.v) = diag(em.P0.v);
end
