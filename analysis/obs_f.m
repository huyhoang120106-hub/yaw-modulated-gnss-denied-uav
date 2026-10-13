function xdot = obs_f(x, u, mdl)
%OBS_F State derivative of the PLAN.md model used for the observability analysis.
%   xdot = OBS_F(x, u, mdl), works for double and sym.
%   x = [p; v; q; b_a; b_g; w] (19): NED position and ground velocity,
%       Hamilton quaternion body->NED, accelerometer and gyro biases, wind (NED).
%   u.omega_m  gyro reading (3x1), u.T thrust [N].
%   mdl        constants from OBS_MODEL_PARAMS.
%   The rotation is built from q by QUAT2ROT_HAMILTON (normalised or not, mdl.normalize_q).
%
%   p'  = v
%   v'  = g e3 - (T/m) R e3 + (1/m) R f_d(v_r),   v_r = R'(v - w)
%   q'  = q * [0; omega_m - b_g] / 2
%   b_a' = b_g' = w' = 0
%   f_d(v_r) = -(d0 + D1 v_r + D2 |v_r| v_r)   (OBS_DRAG)
v = x(4:6);
q = x(7:10);
bg = x(14:16);
w = x(17:19);
R = quat2rot_hamilton(q, mdl.normalize_q);
fd = obs_drag(R, v - w, mdl);
e3 = [0; 0; 1];
vdot = mdl.g*e3 - (u.T/mdl.m)*(R*e3) + (R*fd)/mdl.m;
qdot = quat_mult(q, [0; u.omega_m - bg])/2;
xdot = [v; vdot; qdot; zeros(9, 1)];
end
