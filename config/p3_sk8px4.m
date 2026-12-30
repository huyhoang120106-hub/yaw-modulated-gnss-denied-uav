function p3 = p3_sk8px4(p3, c)
%P3_SK8PX4 Stage B3: apply the consolidated SK8 + Pixhawk 4 values (SK8_PX4_PARAMS, as the 2D
%   WPN_SK8PX4 'WORST') to the 3D parameters, so the 3D truth, E0-3D, Lg-3D and PCRB-3D use the
%   same platform as every 2D stage:
%     G1 gyro bias   Gauss-Markov thermal drift from take-off, b(0) = 0, sigma_inf
%                    c.imu.drift_sig_inf, tau c.imu.drift_tau (P3D Step 1 had the [RU] bias
%                    instability 0.0024 deg/s, tau 100 s)
%     accelerometer  thermal ramp from t_loss to the end of the outage (2D convention)
%     heading        heading sensor = yaw + white noise c.mag.heading_noise (as the 2D E0)
%     GNSS           already equal ([UBX] CEP 2.5 m, white share 0.3, tau 60 s)
p3.imu.bg_gm_sigma = c.imu.drift_sig_inf;   % [rad/s] SOURCE: SK8_PX4_PARAMS (WORST)
p3.imu.bg_gm_tau = c.imu.drift_tau;         % [s] SOURCE: SK8_PX4_PARAMS (WORST)
p3.imu.bg_gm_zero_start = true;             % SOURCE: SK8_PX4_PARAMS (drift from take-off)
p3.imu.q_bg = c.imu.q_bg;                   % [rad/s/sqrt(s)] SOURCE: E0 random walk matched to the drift
p3.imu.acc_ramp_post = true;                % SOURCE: params_default (dT from t_loss over the outage)
p3.mag.heading_noise = c.mag.heading_noise; % [rad] SOURCE: SK8_PX4_PARAMS (main 1 deg)
end
