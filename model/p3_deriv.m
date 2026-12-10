function [xd, f] = p3_deriv(x, w_cmd, wind, pl, g)
%P3_DERIV 6-DoF quadrotor truth model (PLAN.md), NED, Hamilton quaternion body -> NED.
%   [xd, f] = P3_DERIV(x, w_cmd, wind, pl, g), x = [p; v; q; omega; Om] (17x1):
%   position, ground velocity (NED), quaternion [w x y z], body rates (FRD),
%   rotor speeds (4); w_cmd (4x1) commanded steady rotor speeds (SK8: P3_THROTTLE of the throttle); wind (3x1, NED); pl a
%   platform of P3_PARAMS. Returns xd and the specific force f (body):
%     v_r = R'(v - wind), f_d = -(d0 + D1 v_r + D2 |v_r| v_r)
%     T_i, Q_i = P3_ROTOR(Om_i) along -body z at r_i; yaw reaction s_i Q_i
%     f = (-sum(T) e3 + f_d)/m,  v' = g e3 + R f,  q' = q (x) [0; omega]/2
%     J omega' = tau - omega x J omega,  Om' = (w_cmd - Om)/tau_up or tau_down
q = x(7:10);
om = x(11:13);
Om = x(14:17);
R = quat2rot_hamilton(q);
vr = R.'*(x(4:6) - wind);
fd = -(pl.d0 + pl.D1*vr + sqrt(vr.'*vr)*(pl.D2*vr));
[Ti, Qi] = p3_rotor(Om, pl);
f = ([0; 0; -sum(Ti)] + fd)/pl.m;
tau = [-pl.r(2, :)*Ti; pl.r(1, :)*Ti; pl.s*Qi];
tm = pl.tau_up*ones(4, 1);
tm(w_cmd < Om) = pl.tau_down;
qv = q(2:4);
Jo = pl.J*om;
xd = [x(4:6);
      [0; 0; g] + R*f;
      0.5*[-qv.'*om; q(1)*om + [qv(2)*om(3) - qv(3)*om(2); qv(3)*om(1) - qv(1)*om(3); qv(1)*om(2) - qv(2)*om(1)]];
      pl.J\(tau - [om(2)*Jo(3) - om(3)*Jo(2); om(3)*Jo(1) - om(1)*Jo(3); om(1)*Jo(2) - om(2)*Jo(1)]);
      (w_cmd - Om)./tm];   % cross products written out (speed)
end
