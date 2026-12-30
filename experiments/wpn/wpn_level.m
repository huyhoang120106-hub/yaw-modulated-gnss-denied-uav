function [p, w] = wpn_level(p, w, n, name)
%WPN_LEVEL Truth and E0 settings of an IMU grade for the escape study (criterion_escape.md).
%   [p, w] = WPN_LEVEL(p, w, n, name), name 'G1' (current: unchanged, as WP-N), 'G0'
%   (industrial, v1: ADIS16448 defaults of WP1BS_PARAMS), 'I' (industrial, v2: ADIS16448
%   datasheet values, n.esc2.imu_I) or 'T' (tactical: STIM300, n.esc.imu_T). G0 and T are applied as the G0 branch of WPT_LEVEL: white noise
%   densities, Gauss-Markov biases (truth and E0 random walk), Gaussian turn-on biases
%   (truth and E0 prior), no scale / cross-axis or thermal model (w.lvl for WPN_SIMULATE).
switch name
    case 'G1'
        return;
    case 'G0'
        s = wp1bs_params(p);
        g = s.imu(strcmp({s.imu.name}, 'G0'));
    case 'T'
        g = n.esc.imu_T;
    case 'I'
        g = n.esc2.imu_I;
    otherwise
        error('wpn_level:name', 'Unknown IMU grade ''%s''.', name);
end
p.imu.gyro.noise_density = g.gyro_density;
p.imu.acc.noise_density = g.acc_noise;
p.proto2d.est.q_ba = sqrt(g.ba_gm_q);
w.g1.gyro_thermal = 0;
w.g1.bg_gm_zero_start = false;      % the grade's own stationary Gauss-Markov bias (amendment 3 is G1 only)
w.g1.bg_gm_tau = g.bg_gm_tau;
w.g1.bg_gm_sigma = sqrt(g.bg_gm_q*g.bg_gm_tau/2);
w.est.q_bg = sqrt(g.bg_gm_q);
w.est.sig0_s = 0;
w.est.sig0_c = 0;
w.est.sig0_bg = g.sig0_bg;
w.est.sig0_ba = g.sig0_ba(1);
w.lvl = struct('turn_on_gauss', true, 'sig0_bg', g.sig0_bg, 'sig0_ba', g.sig0_ba(:), ...
    'scale', false, 'acc_thermal', 0, 'bg_gm_sig0', g.bg_gm_sig0, ...
    'ba_gm_q', g.ba_gm_q, 'ba_gm_tau', g.ba_gm_tau, 'ba_gm_sig0', g.ba_gm_sig0);
end
