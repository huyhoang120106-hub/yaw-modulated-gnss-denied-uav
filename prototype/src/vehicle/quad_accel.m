function a = quad_accel(R, v, T, wind, qp, g)
%QUAD_ACCEL Translational acceleration of the quadrotor in the world frame.
%   a = g*(-e3) + (T/m)*R*e3 - R*D*R'*(v - wind), with D the linear
%   rotor-drag matrix (per unit mass). The specific force measured by the
%   accelerometer is R'*(a + g*e3).
a = [0; 0; -g] + (T/qp.m)*R(:, 3) - R*(qp.drag*(R'*(v - wind)));
end
