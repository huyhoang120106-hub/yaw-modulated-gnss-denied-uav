function [gyro, acc] = p2d_imu(w_body, f_body, ie, dT, n_gyro, n_acc)
%P2D_IMU Gyroscope (3 axes) and horizontal accelerometer (x, y) of the 2D prototype.
%   [gyro, acc] = P2D_IMU(w_body, f_body, ie, dT, n_gyro, n_acc)
%   w_body: body rates over the step (3x1); f_body: specific force (3x1,
%   P2D_TRUTH_STEP); ie: IMU errors (IMU_DRAW_ERRORS); dT: temperature change;
%   n_gyro (3x1), n_acc (2x1): white noise samples (density x sqrt(rate) x randn).
%     gyro = (I + Sg) w_body + bg0 + cg dT + n_gyro
%     acc  = rows x, y of (I + Sa) f_body + ba0 + ca dT, plus n_acc
gyro = w_body + ie.Sg*w_body + ie.bg0 + ie.cg*dT + n_gyro;
fa = f_body + ie.Sa*f_body + ie.ba0 + ie.ca*dT;
acc = fa(1:2) + n_acc;
end
