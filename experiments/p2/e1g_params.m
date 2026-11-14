function e = e1g_params(p, w)
%E1G_PARAMS Settings of estimator E1g (analysis/staged/env/E1a_criteria.md), WPN_SIMULATE bank member
%   'e1g' (opt.env.e1). p after WPN_SK8PX4 (platform IMU), w = WPR_PARAMS(p).
e.t0 = w.t_straight + w.T_ramp + 10;   % [s] CHECK: start of the G1 window (TI1_CELLS win(1) = 10 s after the speed-up)
e.T_min = 30;                       % [s] NUMERIC: data before the first gust update (150 fixes at 5 Hz)
e.T_upd = 10;                       % [s] NUMERIC: gust-model update period
e.tau_n = 5;                        % [s] NUMERIC: time constant of the accelerometer white-noise estimate
e.sig_floor = 0.05;                 % [m/s] NUMERIC: floor of the gust-state intensity (keeps its process noise positive)
e.an = p.drag.D2(2, 2)/p.drag.D2(1, 1);   % [-] SOURCE: CB Sec. IV-B, D2_yy / D2_xx (as G1)
e.V_min = p.wind.V_min;             % [m/s] SOURCE: params_default V_min (as G1)
e.n_min = 50;                       % [-] CHECK: as G1 (10 s of fixes)
e.est = 'lag12';                   % CHECK: gust statistic, 2 C_1 - C_2 (E1a); 'lag1' = C_1 alone (stage G1c, cond field e1est)
e.acc_nd = p.imu.acc.noise_density; % [m/s^2/sqrt(Hz)] SOURCE: platform accelerometer noise density (datasheet; estimator's nominal)
end
