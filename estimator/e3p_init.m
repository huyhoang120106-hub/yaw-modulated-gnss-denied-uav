function [x, P, s] = e3p_init(acc, head, zg, zb, em)
%E3P_INIT Initial e3p state at hover (E0P_spec.md Section 3, 10): roll and pitch from the accelerometer (gravity direction), yaw from
%   head (GIẢ THUYẾT: the first heading sample stands for PX4's first mag alignment, which needs the 3-axis sample that sens0 does not
%   carry; the yaw is then corrected by the mag fusion, variance EKF2_HEAD_NOISE^2), position from the first GNSS fix, velocity 0,
%   earth field = the WMM value em.mag_ned, body field 0, wind 0, biases 0; covariances of Section 3.
%   [x, P, s] = E3P_INIT(acc, head, zg, zb, em): acc (3 x 1 specific force), head (rad), zg (3 x 1), zb (height, m).
%   s = the side state: step counter, accumulators, the barometer height-bias filter, flags (GNSS, wind), timers.
ix = em.ix;
f = acc(:)/norm(acc);
th = asin(max(min(f(1), 1), -1));
ph = atan2(-f(2), -f(3));
cy = cos(head); sy = sin(head);
Rz = [cy, -sy, 0; sy, cy, 0; 0, 0, 1];
Ry = [cos(th), 0, sin(th); 0, 1, 0; -sin(th), 0, cos(th)];
Rx = [1, 0, 0; 0, cos(ph), -sin(ph); 0, sin(ph), cos(ph)];
x = zeros(ix.nx, 1);
x(ix.nq) = rot2quat(Rz*Ry*Rx);
x(ix.np) = zg(:);
x(ix.nmi) = em.mag_ned;
P = zeros(ix.n);
P(ix.th, ix.th) = diag(em.P0.th);
P(ix.v, ix.v) = diag(em.P0.v);
P(ix.p, ix.p) = diag(em.P0.p);
P(ix.bg, ix.bg) = em.P0.bg*eye(3);
P(ix.ba, ix.ba) = em.P0.ba*eye(3);
P(ix.mi, ix.mi) = em.P0.m*eye(3);
P(ix.mb, ix.mb) = em.P0.m*eye(3);
P(ix.w, ix.w) = em.P0.w*eye(2);
s = struct('n', 0, 'gsum', zeros(3, 1), 'asum', zeros(3, 1), 'nraw', 0, 'zm', [], 'zg', [], 'zv', [], 'zb', [], ...
    'dsum', zeros(2, 1), 'dn', 0, 'dready', false, 'dacc', zeros(2, 1), 'bias', 0, 'Pb', max(em.bias_var_min, em.R_baro), ...
    'gps', logical(em.init_gps_lim), 't_fix', 0, 't_ok', 0, 'chk', logical(em.init_gps_lim), 't_pf', 0, 't_vf', 0, 'wind_on', false, 'hr', 0, 'om', zeros(3, 1), 'zb_last', zb, ...
    'bcoef', em.bcoef, 'mcoef', em.mcoef, 'cal_used', 0);    % the drag coefficients in use (the in-flight calibration may replace them)
if isfield(em, 'R_hd')
    s.hd = struct('sc', [0; 0], 't', 0, 'n_fused', 0, 'n_rej', 0, 'n_reset', 0, 'n_reset_g', 0);   % heading fusion (e0p_def_hd): sample sum, time since the last fusion, counters
end
end

function q = rot2quat(R)
% rotation matrix (body -> NED) to a Hamilton quaternion [w x y z]
t = trace(R);
if t > 0
    s = 2*sqrt(1 + t);
    q = [s/4; (R(3, 2) - R(2, 3))/s; (R(1, 3) - R(3, 1))/s; (R(2, 1) - R(1, 2))/s];
else
    [~, i] = max(diag(R));
    switch i
        case 1
            s = 2*sqrt(1 + R(1, 1) - R(2, 2) - R(3, 3));
            q = [(R(3, 2) - R(2, 3))/s; s/4; (R(1, 2) + R(2, 1))/s; (R(1, 3) + R(3, 1))/s];
        case 2
            s = 2*sqrt(1 + R(2, 2) - R(1, 1) - R(3, 3));
            q = [(R(1, 3) - R(3, 1))/s; (R(1, 2) + R(2, 1))/s; s/4; (R(2, 3) + R(3, 2))/s];
        otherwise
            s = 2*sqrt(1 + R(3, 3) - R(1, 1) - R(2, 2));
            q = [(R(2, 1) - R(1, 2))/s; (R(1, 3) + R(3, 1))/s; (R(2, 3) + R(3, 2))/s; s/4];
    end
end
q = q/norm(q);
end
