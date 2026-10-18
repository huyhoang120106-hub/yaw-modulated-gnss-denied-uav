function [h, H] = meas_heading(x)
%MEAS_HEADING Magnetometer heading psi = atan2(R21, R11).
%   With a body-frame perturbation the heading changes like the ZYX Euler
%   yaw rate: dpsi = (sin(phi)*dth_y + cos(phi)*dth_z)/cos(theta).
ix = eskf_index();
e = rot_to_euler(x.R);
h = e(3);
H = zeros(1, ix.n);
H(1, ix.th) = [0, sin(e(1)), cos(e(1))]/cos(e(2));
end
