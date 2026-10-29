function [p, w] = wpn_sk8px4(p, w, c)
%WPN_SK8PX4 Apply the consolidated SK8 + Pixhawk 4 values (SK8_PX4_PARAMS) to the 2D stack.
%   [p, w] = WPN_SK8PX4(p, w, c), p = params_default(), w = WPR_PARAMS(p), c =
%   SK8_PX4_PARAMS(p). Changes only the values that params_default / WPR_PARAMS take from
%   elsewhere (analysis/platform_consolidation.md); truth and E0 change together:
%     GNSS          [UBX] CEP 2.5 m split into Gauss-Markov and white parts (was PLAN.md)
%     magnetometer  [IST] quantization heading noise, no disturbance (was PLAN.md 0.5 deg)
%     G1 gyro bias  [ICM] ZRO temperature drift (tempco x dT), no Gauss-Markov term, E0
%                   random walk from the same drift (was the MPU-6050 Allan proxy [RU])
%   Airframe, drag, accelerometer and wind are unchanged (already SK8 / ICM-20689). IMU
%   grades I and T are applied afterwards by WPN_LEVEL (only the IMU swapped).
p.gnss.sigma_h = c.gnss.sigma_h;
p.gnss.gm_tau = c.gnss.tau;
p.gnss.sigma_white = c.gnss.sigma_white;
p.mag.heading_noise = c.mag.heading_noise;
p.mag.disturbance = c.mag.disturbance;
p.imu.temp.dT = c.imu.dT;
w.g1.gyro_thermal = c.imu.gyro_thermal;
w.g1.bg_gm_sigma = c.imu.bg_gm_sigma;
w.est.q_bg = c.imu.q_bg;
end
