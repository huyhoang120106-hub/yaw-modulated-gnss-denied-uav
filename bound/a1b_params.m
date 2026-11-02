function P = a1b_params(p, c, n, v_ground, wbar, sigma)
%A1B_PARAMS Parameters of the stage A1b bound (A1b_criteria.md) for one flight.
%   P = A1B_PARAMS(p, c, n, v_ground, wbar, sigma): p after WPN_SK8PX4 (G1 WORST), c =
%   SK8_PX4_PARAMS(p), n = WPN_PARAMS(p); straight flight North at v_ground in mean wind
%   wbar (2x1, blowing toward) with Dryden gust std sigma.
P.g = p.g;
P.m = p.uav.m;
P.D2 = p.drag.D2(1:2, 1:2);              % SOURCE: CB quadratic drag (truth)
P.v_ground = v_ground;
P.v0 = v_ground*[1; 0];
P.wbar = wbar;
P.sigma = sigma;
P.L = mil_low_altitude(n.test_alt, p.wind.mil);
P.V_min = n.V_min;
P.acc_nd = p.imu.acc.noise_density;      % SOURCE: ICM Table 2
P.gyro_nd = p.imu.gyro.noise_density;    % SOURCE: ICM Table 1
P.q_bg = c.imu.q_bg;                     % DESIGN: the G1 drift as a random walk (E0-matched)
P.gm_sigma = p.gnss.sigma_h;
P.gm_tau = p.gnss.gm_tau;
P.gnss_white = p.gnss.sigma_white;
P.dt = 0.02;                             % NUMERIC: bound step (criteria)
P.gnss_every = round(1/(p.gnss.rate*P.dt));
P.T_pre = 300;                           % NUMERIC: pre-loss steady state (criteria)
P.T_post = 300;                          % NUMERIC: horizon (as P2)
P.gust_off = 0;
P.imu_off = 0;
c_std = p.imu.acc.temp_coef_bound/sqrt(3)*p.imu.temp.dT/p.outage.duration;   % thermal ramp rate
eps_std = p.drag.est_rel_error/sqrt(3);
d2r = pi/180;
P.P0 = diag([10 10, 5 5, 0.1 0.1, p.imu.acc.bias_bound/sqrt(3)*[1 1], c_std*[1 1], ...
    p.imu.gyro.bias_bound/sqrt(3)*[1 1], 0 0 0, 10 10, eps_std*[1 1], p.gnss.sigma_h*[1 1]].^2);
D = wpn_dryden2(10, P.dt, max(sigma, eps), P.L);
P.P0(13:15, 13:15) = D.P0;               % stationary gust state (independent of V)
P.scale_std = p.imu.acc.scale_bound/sqrt(3);   % SOURCE: ICM Table 2 typ +/-2 %, uniform (A1c)
P.scale_on = 0;
P.ix_reset_O3 = [3 4 5 6 7 8 13 14 15 16 17];   % O3 sets velocity, tilt, b_a, gust and mean wind
P.d2r = d2r;
end
