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
n3.e3p.hacc = r.gnss_sig;                                       % the errors are taken against the logged GNSS position: it has no slow error of its own here, for any filter
n3.e3p.vacc = r.gnss_sig*p3.gnss.vert;
p3.gnss.white = r.gnss_sig;
p3.gnss.sigma_h = r.gnss_slow;
p3.mag.heading_noise = r.head_sig;                              % one compass sample; RF_STEP uses it once per sample
n3.e3p.mag_B_ned = d.B(:);
b = struct('p', p, 'c', c, 'p3', p3, 'n3', n3, 'r', r);
end
