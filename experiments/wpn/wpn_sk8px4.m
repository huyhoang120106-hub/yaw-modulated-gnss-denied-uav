function [p, w] = wpn_sk8px4(p, w, c, drift)
%WPN_SK8PX4 Apply the consolidated SK8 + Pixhawk 4 values (SK8_PX4_PARAMS) to the 2D stack.
%   [p, w] = WPN_SK8PX4(p, w, c, drift), p = params_default(), w = WPR_PARAMS(p), c =
%   SK8_PX4_PARAMS(p). Changes only the values that params_default / WPR_PARAMS take from
%   elsewhere (analysis/platform_consolidation.md); truth and E0 change together:
%     GNSS          [UBX] CEP 2.5 m split into Gauss-Markov and white parts (was PLAN.md)
%     magnetometer  heading noise c.mag.heading_noise (main 1 deg, DESIGN; set c.mag.heading_set),
%                   no disturbance (was PLAN.md 0.5 deg)
%     G1 gyro bias  drift 'WORST' (default, main; criterion v2 amendment 3): Gauss-Markov
%                   thermal drift from take-off, b(0) = 0, sigma_inf c.imu.drift_sig_inf, tau
%                   c.imu.drift_tau; 'LOWER' (sensitivity): no drift. No ramp after t_loss, no
%                   MPU-6050 Allan proxy [RU]. E0 is the same for both levels: gyro-bias random
%                   walk c.imu.q_bg = the Gauss-Markov driving intensity.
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
w.g1.gyro_thermal = 0;
switch drift
    case 'WORST'
        w.g1.bg_gm_sigma = c.imu.drift_sig_inf;
        w.g1.bg_gm_tau = c.imu.drift_tau;
        w.g1.bg_gm_zero_start = true;
    case 'LOWER'
        w.g1.bg_gm_sigma = 0;
        w.g1.bg_gm_zero_start = false;
    otherwise
        error('wpn_sk8px4:drift', 'Unknown drift level ''%s''.', drift);
end
w.est.q_bg = c.imu.q_bg;
end
