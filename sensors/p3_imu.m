function [gyro, acc] = p3_imu(om, f, t, bgm, D, k, p, p3)
%P3_IMU ICM-20689 IMU sample k (G1) of a Phase 3D run.
%   [gyro, acc] = P3_IMU(om, f, t, bgm, D, k, p, p3): om, f the mean body rate and
%   specific force over the sample interval (body FRD), t its end time, bgm the
%   G1 gyro Gauss-Markov bias, D = P3_DRAW_RUN:
%     gyro = (I + Sg) om + bg0 + cg dT + bgm + n_g
%     acc  = (I + Sa) f  + ba0 + ca dT + n_a
%   dT = p.imu.temp.dT min(t/p3.imu.t_warm, 1); white noise density x sqrt(rate).
ie = D.ie;
dT = p.imu.temp.dT*min(t/p3.imu.t_warm, 1);
r = sqrt(p.imu.rate);
gyro = om + ie.Sg*om + ie.bg0 + ie.cg*dT + bgm + p.imu.gyro.noise_density*r*D.Ngyro(:, k);
acc = f + ie.Sa*f + ie.ba0 + ie.ca*dT + p.imu.acc.noise_density*r*D.Nacc(:, k);
end
