function ie = imu_draw_errors(imu, u)
%IMU_DRAW_ERRORS IMU errors of one run, uniform within the datasheet bounds.
%   ie = IMU_DRAW_ERRORS(imu, u) with imu = p.imu and u (30x1) uniform in [-1, 1]
%   (CLAUDE.md: bias, scale factor and cross-axis drawn per run, unknown to the
%   estimator; temperature drift = datasheet coefficient x dT). Each element is
%   its bound times one entry of u:
%     u(1:3)    accelerometer initial bias        -> ie.ba0  (imu.acc.bias_bound)
%     u(4:6)    accelerometer temperature coef.   -> ie.ca   (imu.acc.temp_coef_bound)
%     u(7:9)    accelerometer scale factors       -> diag(ie.Sa)     (imu.acc.scale_bound)
%     u(10:15)  accelerometer cross-axis          -> off-diag(ie.Sa) (imu.acc.cross_axis_bound)
%     u(16:30)  the same for the gyroscope        -> ie.bg0, ie.cg, ie.Sg
%   Measurement model of each triad: y = (I + S) x + b0 + c dT + n.
if numel(u) ~= 30
    error('imu_draw_errors:size', 'u must have 30 elements.');
end
u = u(:);
ie.ba0 = imu.acc.bias_bound*u(1:3);
ie.ca = imu.acc.temp_coef_bound*u(4:6);
ie.Sa = misalignment(u(7:15), imu.acc.scale_bound, imu.acc.cross_axis_bound);
ie.bg0 = imu.gyro.bias_bound*u(16:18);
ie.cg = imu.gyro.temp_coef_bound*u(19:21);
ie.Sg = misalignment(u(22:30), imu.gyro.scale_bound, imu.gyro.cross_axis_bound);
end

function S = misalignment(u, scale_bound, cross_bound)
% Diagonal: scale factors u(1:3); off-diagonal, column order: cross-axis u(4:9).
S = diag(scale_bound*u(1:3));
off = [2 3 4 6 7 8];
S(off) = cross_bound*u(4:9);
end
