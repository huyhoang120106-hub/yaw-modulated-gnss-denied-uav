function e = rot_to_euler(R)
%ROT_TO_EULER ZYX Euler angles [roll; pitch; yaw] of R = Rz(yaw)*Ry(pitch)*Rx(roll).
e = [atan2(R(3,2), R(3,3));
     -asin(max(min(R(3,1), 1), -1));
     atan2(R(2,1), R(1,1))];
end
