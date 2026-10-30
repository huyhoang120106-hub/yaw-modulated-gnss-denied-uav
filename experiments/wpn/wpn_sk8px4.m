function [p, w] = wpn_sk8px4(p, w, c, drift)
%WPN_SK8PX4 Apply the consolidated SK8 + Pixhawk 4 values (SK8_PX4_PARAMS) to the 2D stack.
%   [p, w] = WPN_SK8PX4(p, w, c, drift), p = params_default(), w = WPR_PARAMS(p), c =
%   SK8_PX4_PARAMS(p). Changes only the values that params_default / WPR_PARAMS take from
%   elsewhere (analysis/platform_consolidation.md); truth and E0 change together:
%     GNSS          [UBX] CEP 2.5 m split into Gauss-Markov and white parts (was PLAN.md)
%     magnetometer  heading noise c.mag.heading_noise (main 1 deg, DESIGN; set c.mag.heading_set),
%                   no disturbance (was PLAN.md 0.5 deg)
%     G1 gyro bias  drift 'WORST' (default, main): [ICM] ZRO temperature drift (tempco x dT);
%                   'LOWER' (sensitivity): no gyro temperature drift. No Gauss-Markov term
%                   (was the MPU-6050 Allan proxy [RU]). E0 is the same for both levels: its
%                   gyro-bias random walk covers the WORST drift ramp (criterion v2 amendment 2).
%   Airframe, drag, accelerometer and wind are unchanged (already SK8 / ICM-20689). IMU
%   grades I and T are applied afterwards by WPN_LEVEL (only the IMU swapped).
p.gnss.sigma_h = c.gnss.sigma_h;
p.gnss.gm_tau = c.gnss.tau;
p.gnss.sigma_white = c.gnss.sigma_white;
p.mag.heading_noise = c.mag.heading_noise;
p.mag.disturbance = c.mag.disturbance;
p.imu.temp.dT = c.imu.dT;
if nargin < 4 || isempty(drift)
    drift = 'WORST';
end
switch drift
    case 'WORST'
        w.g1.gyro_thermal = c.imu.gyro_thermal;
    case 'LOWER'
        w.g1.gyro_thermal = c.imu.gyro_thermal_lower;
    otherwise
        error('wpn_sk8px4:drift', 'Unknown drift level ''%s''.', drift);
end
w.g1.bg_gm_sigma = c.imu.bg_gm_sigma;
w.est.q_bg = c.imu.q_bg;
end
