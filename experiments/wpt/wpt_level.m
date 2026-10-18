function [p, w] = wpt_level(p, w, s, name)
%WPT_LEVEL Truth and estimator settings of IMU level G1, G0 or G2 (WP-T).
%   [p, w] = WPT_LEVEL(p, w, s, name), s = WP1BS_PARAMS(p), w = WPR_PARAMS(p).
%   Definitions in analysis/decision_criterion_wpt.md; the estimator's sensor model
%   follows the level.
%     G1  unchanged (WP-R ... WP-C3).
%     G2  gyro thermal drift on (ICM coefficient x dT), no Gauss-Markov bias;
%         estimator gyro-bias random walk = the G2 (Phase 2) value.
%     G0  RotorS / PX4-SITL ADIS16448: white noise densities, Gaussian turn-on
%         biases, Gauss-Markov gyro and accelerometer biases from zero, no scale
%         factor, cross-axis or thermal drift (w.lvl for WPR_SIMULATE); estimator
%         noise densities, bias random walks sqrt(driving PSD) and bias priors of
%         G0, s and c priors 0 (so the A1 tilt noise q_c is 0).
names = {s.imu.name};
g = s.imu(strcmp(names, name));
switch name
    case 'G1'
    case 'G2'
        w.g1.gyro_thermal = 1;
        w.g1.bg_gm_sigma = g.bg_gm_sig0;
        w.est.q_bg = g.q_bg;
    case 'G0'
        p.imu.gyro.noise_density = g.gyro_density;
        p.imu.acc.noise_density = g.acc_noise;
        p.proto2d.est.q_ba = sqrt(g.ba_gm_q);
        w.g1.gyro_thermal = 0;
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
    otherwise
        error('wpt_level:name', 'Unknown IMU level ''%s''.', name);
end
end
