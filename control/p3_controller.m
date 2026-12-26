function [w_cmd, info] = p3_controller(st, ref, cg, pl, g)
%P3_CONTROLLER Cascaded 3D multirotor controller (stage B3a, analysis/staged/B3a_criteria.md).
%   [w_cmd, info] = P3_CONTROLLER(st, ref, cg, pl, g)
%   st:  p, v (3x1 NED), R (body FRD -> NED), om (3x1 body rates), wind (3x1 NED), dm (drag
%        model d0, D1, D2 used for the feed-forward)
%   ref: p, v, a (3x1 NED), psi [rad]
%   cg:  Kp_h, Kd_h, Kp_z, Kd_z, K_R, K_w [1/s], tilt_max [rad], kq (yaw torque / thrust at
%        hover [m]), Mi (4x4 inverse of the mixer), T_min, T_max (rotor thrust limits)
%   Position: a_cmd = a_ref + Kp e_p + Kd e_v; F = m (a_cmd - g e3 - d); T = |F|, body z = -F/T,
%   tilt clamped by scaling the horizontal part of F. Attitude: R_des = ZYX Euler with yaw psi
%   and body z (stage B3a fix: heading convention of the trim),
%   e_R = vee(R_des'R - R'R_des)/2, om_des = -K_R e_R, tau = J K_w (om_des - om) + om x J om.
%   Mixer: rotor thrusts Mi [T; tau]; when a rotor leaves [T_min, T_max] the yaw torque is
%   reduced first (yaw lowest priority, PX4 practice), then clamped; w_cmd = P3_SPEED of them.
%   The body z rate command is limited to cg.yawrate_max (PX4 MPC_YAWRAUTO_MAX).
%   info: T, tilt (of the command), tilt_sat, clamp (any rotor clamped).
ep = ref.p - st.p;
ev = ref.v - st.v;
a_cmd = ref.a + [cg.Kp_h*ep(1:2) + cg.Kd_h*ev(1:2); cg.Kp_z*ep(3) + cg.Kd_z*ev(3)];
vr = st.R.'*(st.v - st.wind);
fd = -(st.dm.d0 + st.dm.D1*vr + sqrt(vr.'*vr)*(st.dm.D2*vr));
d = st.R*fd/pl.m;                       % drag specific force, NED
F = pl.m*(a_cmd - [0; 0; g] - d);       % desired thrust force (points up: F(3) < 0)
F(3) = min(F(3), -0.1*pl.m*g);          % keep a minimum upward thrust (NUMERIC)
h = norm(F(1:2));
tmax = tan(cg.tilt_max)*(-F(3));
sat = h > tmax;
if sat
    F(1:2) = F(1:2)*tmax/h;
end
T = norm(F);
zb = -F/T;
% desired attitude: ZYX Euler (yaw psi, then pitch, roll) whose body z is zb, the convention of
% P3_TRIM / A3_TRIM (heading = direction of the body x projection)
cp = cos(ref.psi);
sp = sin(ref.psi);
zr = [cp*zb(1) + sp*zb(2); -sp*zb(1) + cp*zb(2); zb(3)];   % Rz(-psi) zb
ph = asin(min(max(-zr(2), -1), 1));
th = atan2(zr(1), zr(3));
cf = cos(ph); sf = sin(ph); ct = cos(th); stt = sin(th);
Rd = [ct*cp, sf*stt*cp - cf*sp, cf*stt*cp + sf*sp;
      ct*sp, sf*stt*sp + cf*cp, cf*stt*sp - sf*cp;
      -stt, sf*ct, cf*ct];
E = Rd.'*st.R - st.R.'*Rd;
eR = 0.5*[E(3, 2); E(1, 3); E(2, 1)];
om_d = -cg.K_R*eR;
% yaw-rate limit (stage B3a fix: PX4 MPC_YAWRAUTO_MAX); the body z rate carries the yaw
om_d(3) = min(max(om_d(3), -cg.yawrate_max), cg.yawrate_max);
o = st.om;
Jo = pl.J*o;
tau = pl.J*(cg.K_w*(om_d - o)) + [o(2)*Jo(3) - o(3)*Jo(2); o(3)*Jo(1) - o(1)*Jo(3); o(1)*Jo(2) - o(2)*Jo(1)];
Ti = cg.Mi*[T; tau];
clamp = any(Ti < cg.T_min | Ti > cg.T_max);
if clamp
    % yaw has the lowest priority (stage B3a fix, as the PX4 mixer): shrink the yaw torque
    % until the rotors fit, then clamp whatever remains
    Ty = cg.Mi(:, 4)*tau(3);
    T0 = Ti - Ty;
    k = 1;
    for it = 1:20
        k = k/2;
        if all(T0 + k*Ty >= cg.T_min & T0 + k*Ty <= cg.T_max)
            break;
        end
    end
    lo = k;
    hi = min(2*k, 1);
    for it = 1:20
        mid = (lo + hi)/2;
        if all(T0 + mid*Ty >= cg.T_min & T0 + mid*Ty <= cg.T_max)
            lo = mid;
        else
            hi = mid;
        end
    end
    Ti = T0 + lo*Ty;
end
Ti = min(max(Ti, cg.T_min), cg.T_max);
w_cmd = p3_speed(Ti, pl);
info = struct('T', T, 'tilt', acos(min(zb(3), 1)), 'tilt_sat', sat, 'clamp', clamp);
end
