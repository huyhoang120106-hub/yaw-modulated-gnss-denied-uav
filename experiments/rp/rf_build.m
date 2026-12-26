function b = rf_build(d, set)
%RF_BUILD Parameters of the filters for one recorded flight (RF stage A): S8's own (P3N_SETUP), with this flight's gravity, earth field and inertial sensor.
%   b = RF_BUILD(d, set): d = the streams of RF_CONVERT.PY, set = the start setting (RF_PARAMS, default the one in force). b: p, c, p3, n3 for P3N_FLYER_MAKE, r = RF_PARAMS.
if nargin < 2
    set = [];
end
r = rf_params(d.acc_id, set);
p = params_default();
c = sk8_px4_params(p);
p = wpn_sk8px4(p, wpr_params(p), c, 'WORST');
p.g = d.g;
p.imu.gyro.noise_density = r.gyro_nd;
p.imu.acc.noise_density = r.acc_nd;
p3 = p3_sk8px4(p3_params(p), c);
p3.baro.noise_pa = r.baro_sig*p3.baro.rho*p.g;                  % one barometer noise for every filter; the PX4 port has this value already
n3 = p3n_params(p, p3);
p3.mag.heading_noise = r.head_sig*sqrt(max(double(d.n)/max(numel(d.km), 1), 1));    % per 200 Hz step: one compass sample's information, not one per step
n3.e3p.mag_B_ned = d.B(:);
b = struct('p', p, 'c', c, 'p3', p3, 'n3', n3, 'r', r);
end
