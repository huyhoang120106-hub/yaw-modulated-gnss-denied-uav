function em = e3p_model(p, c, p3, u_drag, n3p, over)
%E3P_MODEL Model and settings of e3p, the PX4 EKF2 v1.15.4-class filter (E0P_spec.md Sections 4-8, 14).
%   em = E3P_MODEL(p, c, p3, u_drag, n3p, over): p after WPN_SK8PX4, c = SK8_PX4_PARAMS, p3 after P3_SK8PX4, u_drag (3 x 1) the
%   estimator's drag error draw in [-1, 1] (as E3_MODEL), n3p = n3.e3p of P3N_PARAMS (the only part of P3N_PARAMS the estimator gets).
%   over (optional struct, the flyer configuration): drag_ctrl, bcoef_from_dm (true: BCOEF = 0.5 rho m / D2 of the estimator's
%   nominal law, E0P_spec.md Section 6), mcoef. Defaults: the PX4 shipped values (drag fusion off, BCOEF 100, MCOEF 0.15).
%   Only the model inputs are read here (no truth). em.dm is the nominal drag law the controller's feed-forward uses (as E3_MODEL).
if nargin < 6 || isempty(over)
    over = struct();
end
em = n3p;
em.g = p.g;
em.m = p3.plat(1).m;
em.dt = n3p.predict_us/n3p.us_per_s;
em.imu_rate = p.imu.rate;
em.sub = round(p.imu.rate*em.dt);             % raw IMU samples per filter step (2)
em.dt_raw = 1/p.imu.rate;
em.ge = round(p.imu.rate/p3.gnss.rate);     % raw IMU samples per GNSS interval (the calibration's block length)
em.rho = n3p.rho0;
em.dm = struct('d0', zeros(3, 1), 'D1', zeros(3), 'D2', p3.plat(1).D2*diag(1 + p.drag.est_rel_error*u_drag(:)));
em.bcoef = [n3p.bcoef_def; n3p.bcoef_def];
em.mcoef = n3p.mcoef_def;
em.drag_ctrl = pick(over, 'drag_ctrl', n3p.drag_ctrl);
if pick(over, 'bcoef_from_dm', false)
    dd = diag(em.dm.D2);
    em.bcoef = 0.5*em.rho*em.m./dd(1:2);
end
em.mcoef = pick(over, 'mcoef', em.mcoef);
em.mag_ned = n3p.mag_B_ned(:)*n3p.gauss_per_uT;   % gauss, NED: the WMM lookup the filter is given (declination 0)
em.decl = atan2(em.mag_ned(2), em.mag_ned(1));
% measurement variances (E0P_spec.md Section 5), floor r_floor^2 on every one
fl = n3p.r_floor^2;
vs = max(n3p.sacc, n3p.gps_v_noise);
em.R_vel = max([vs^2; vs^2; (n3p.vz_factor*vs)^2], fl);
em.R_pos = min(max(max(n3p.hacc, n3p.gps_p_noise)^2, fl), n3p.noaid_noise^2);
em.R_hgt = min(max(max(n3p.vacc, n3p.vz_factor*n3p.gps_p_noise)^2, fl), n3p.noaid_noise^2);
em.R_baro = n3p.baro_noise^2;
em.R_mag = max(n3p.mag_noise, n3p.r_floor)^2;
em.R_drag = max(n3p.drag_noise, n3p.drag_noise_min);
em.R_grav = max(n3p.grav_noise, n3p.r_floor)^2;
em.R_dec = n3p.decl_sig^2;
if pick(over, 'head_fuse', false)
    % flyer e0p_def_hd: PX4's yaw observation (yaw_fusion.cpp) of the same heading sample as E2. Variance = the noise E2 is given (E3_MODEL em.R_head)
    % of the mean of em.sub raw samples, floor sq(0.01) rad^2 as ev_yaw_control.cpp:48. The field exists for this flyer only.
    em.R_hd = max(p3.mag.heading_noise^2/em.sub, fl);
end
% initial covariance (E0P_spec.md Section 3)
vi = max(n3p.gps_v_noise, n3p.r_floor);
pi_ = max(n3p.gps_p_noise, n3p.r_floor);
em.P0 = struct('th', [n3p.tilt_sig0; n3p.tilt_sig0; n3p.head_noise].^2, 'v', [vi; vi; n3p.vz_factor*vi].^2, ...
    'p', [pi_; pi_; n3p.baro_noise].^2, 'bg', n3p.gyro_bias_sig0^2, 'ba', n3p.accel_bias_sig0^2, 'm', n3p.mag_noise^2, ...
    'w', n3p.wind_sig0^2);
em.ix = e3p_index();
end

function v = pick(s, name, default)
if isfield(s, name)
    v = s.(name);
else
    v = default;
end
end
