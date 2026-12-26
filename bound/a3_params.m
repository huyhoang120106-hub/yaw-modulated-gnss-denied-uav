function P = a3_params(p, p3, mp, wbar, sigma, D1, D2)
%A3_PARAMS Parameters of the 3D linear model / PCRB-3D (stage B3b) for one flight.
%   P = A3_PARAMS(p, p3, mp, wbar, sigma, D1, D2): straight North at mp.v, mean wind wbar (3x1
%   NED, horizontal), Dryden sigma_u = sigma, drag law D1, D2 (3x3, body). p after WPN_SK8PX4,
%   p3 after P3_SK8PX4 (the consolidated platform, as every 2D stage).
P.g = p.g;
P.m = mp.pl.m;
P.D1 = D1;
P.D2 = D2;
P.v0 = [mp.v; 0; 0];
P.wbar = wbar(:);
P.psi = 0;                               % SOURCE: course and heading North (mission)
P.sigma = sigma;
P.rw = p3.wind.sigma_w/p3.wind.sigma_u;  % SOURCE: MIL-F-8785C ratio at the altitude (P3_WIND_CASE)
P.Lu = p3.wind.L_u;
P.Lv = p3.wind.L_v;
P.Lw = p3.wind.L_w;
P.V_min = p3.wind.V_min;
P.acc_nd = p.imu.acc.noise_density;      % SOURCE: ICM Table 2
P.gyro_nd = p.imu.gyro.noise_density;    % SOURCE: ICM Table 1
P.dt = 0.02;                             % NUMERIC: model step, 50 Hz blocks (as A1b)
P.q_bg = p3.imu.q_bg;                    % SOURCE: E0 random walk matched to the G1 drift (P3_SK8PX4)
P.gm_sigma = p3.gnss.sigma_h*[1; 1; p3.gnss.vert];
P.gm_tau = p3.gnss.tau;
P.gnss_white = p3.gnss.white*[1; 1; p3.gnss.vert];
P.gnss_every = round(1/(p3.gnss.rate*P.dt));
P.baro_sigma = p3.baro.noise_pa/(p3.baro.rho*p.g)*sqrt(1/(p3.baro.rate*P.dt));   % [m] per 50 Hz step, same information rate as 20 Hz
P.head_sigma = p3.mag.heading_noise*sqrt(p.sim.dt_filter/P.dt);   % [rad] per 50 Hz step (200 Hz heading, as E0)
P.T_pre = 300;                           % NUMERIC: pre-loss steady state (as A1b)
P.T_post = 300;                          % NUMERIC: horizon (as P2)
P.v_ground = mp.v;
P.gust_off = 0;
P.imu_off = 0;
c_std = p.imu.acc.temp_coef_bound/sqrt(3)*p.imu.temp.dT/p.outage.duration;   % thermal ramp rate after t_loss (as A1B_PARAMS)
bb = p3.baro.bias_pa/(p3.baro.rho*p.g)/sqrt(3);
d1 = diag(D1);
d2 = diag(D2);
P.sD1 = 0.25*d1;                         % RANGE: B1g Lg prior (delta D1 0.25 D1n)
P.sD2 = 0.55*d2;                         % RANGE: B1g Lg prior (delta D2 0.55 D2n)
M = a3_model(setfield(P, 'sigma', max(sigma, eps)), false); %#ok<SFLD>
X0 = diag([10*[1 1 1], 5*[1 1 1], 0.1*[1 1 1], p.imu.acc.bias_bound/sqrt(3)*[1 1 1], c_std*[1 1 1], ...
    p.imu.gyro.bias_bound/sqrt(3)*[1 1 1], zeros(1, 5), 10 10, P.sD1(:).', P.sD2(:).', P.gm_sigma(:).', bb].^2);
X0(19:23, 19:23) = gust_P0(M, P);
P.P0 = X0;
end

function X = gust_P0(M, P)
% stationary covariance of the gust states (discrete Lyapunov by iteration)
ix = 19:23;
A = M.Phi(ix, ix);
Q = M.Qd(ix, ix);
X = zeros(5);
for k = 1:200000
    Xn = A*X*A.' + Q;
    if max(abs(Xn(:) - X(:))) < 1e-14*max(abs(Xn(:)))
        X = Xn;
        break;
    end
    X = Xn;
end
end
