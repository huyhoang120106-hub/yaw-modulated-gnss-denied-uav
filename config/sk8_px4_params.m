function c = sk8_px4_params(p)
%SK8_PX4_PARAMS Consolidated platform of the 2D stack: SK8 airframe (CB) with the Pixhawk 4 sensors.
%   c = SK8_PX4_PARAMS(p), p = params_default(). User decision 2026-10-29: keep SK8 / CB;
%   sensor values from the Pixhawk 4 suite datasheets only (analysis/platform_consolidation.md).
%   WPN_SK8PX4 applies the values that differ from params_default. Every value carries one
%   class tag (PLATFORM_PARAM_CLASSES):
%     PLATFORM: an SK8 value from [CB], or computed from such values
%     SENSOR:   a Pixhawk 4 sensor datasheet value, [ICM], [IST], [UBX] or [MS], or computed from them
%     DESIGN:   a choice of the study, with its rationale
%     NUMERIC:  a unit conversion or numerical setting
%   [CB]  Chen & Bai, IEEE TAES 62 (2026) 528-537 (SK8).
%   [ICM] TDK InvenSense ICM-20689, DS-000114 rev 2.2, Tables 1-3.
%   [IST] iSentek IST8310 datasheet v1.5, Sec. 4.4.
%   [UBX] u-blox NEO-M8 data sheet UBX-15031086 R14, Table 1.
%   [MS]  TE MS5611-01BA03 data sheet 06/2017 (Pixhawk 4 barometer; confirmed SENSOR, user 2026-10-30).
%   [PAR] Parrot Drones, US 10,191,080 B2 (2019), Description: quadricopter IMU "between +30 C and
%         +60 C during a same use" (no rate given).
%   [PX4] PX4 docs, "Pixhawk 4": ICM-20689 (+ BMI055), IST8310, MS5611, NEO-M8N (names the suite).
d2r = pi/180;                       % [rad/deg] NUMERIC: definition of the degree

% --- airframe and aerodynamics (2D truth) ----------------------------------------------------
c.g = p.g;                          % [m/s^2] DESIGN: standard gravity (3rd CGPM, 1901), a physical constant rather than a platform value
c.m = p.uav.m;                      % [kg] PLATFORM: [CB] Table II
c.d0 = p.drag.d0(1:2);              % [N] PLATFORM: [CB] Sec. IV-B, the quadratic fit has no offset
c.D1 = p.drag.D1(1:2, 1:2);         % [N s/m] PLATFORM: [CB] Sec. IV-B, quadratic-only fit
c.D2 = p.drag.D2(1:2, 1:2);         % [N s^2/m^2] PLATFORM: [CB] Sec. IV-B, quadratic fit (0.36, 0.28)
c.D1_linear_fit = p.drag.linear_fit.D1(1:2, 1:2);   % [N s/m] PLATFORM: [CB] Sec. IV-B, linear fit (sensitivity case)
c.drag_est_rel = p.drag.est_rel_error;   % [-] DESIGN: user 2026-10-13, estimator D2 off the truth by up to 15% to avoid an inverse crime; [CB] give no fit uncertainty; k_d is a consider state
c.motor_to_motor = p.uav.motor_to_motor;   % [m] PLATFORM: [CB] Table II (3D only)
c.thrust_poly = p.thrust.poly;      % [N] PLATFORM: [CB] eq. (30) (3D only)

% --- rates -----------------------------------------------------------------------------------
c.imu_rate = p.imu.rate;            % [Hz] PLATFORM: [CB] Table II, IMU at 200 Hz
c.mag_rate = p.mag.rate;            % [Hz] PLATFORM: [CB] Sec. IV-A, logged with the IMU (within the IST8310 maximum output rate of 200 Hz)
c.gnss_rate = p.gnss.rate;          % [Hz] PLATFORM: [CB] Table II, 5 Hz (the NEO-M8N maximum with GPS and GLONASS)

% --- wind ------------------------------------------------------------------------------------
c.wind_speed = p.wind.mean_speed;   % [m/s] PLATFORM: [CB] Table III, calibration flight 7.00 m/s
c.wind_dir = p.wind.mean_dir;       % [rad] DESIGN: 30 deg off the heading, so that both drag axes (x ~= y) are loaded
c.sigma_u = p.wind.sigma_u;         % [m/s] DESIGN: Dryden intensity, middle of the PLAN.md sweep 0.5-3 m/s; [CB] report none
c.altitude = p.wind.altitude;       % [m] DESIGN: 20 m, middle of the PLAN.md sweep 10-50 m (sets the Dryden scale)
c.V_min = p.wind.V_min;             % [m/s] DESIGN: floor of the Dryden convection speed in hover (PLAN.md)
c.L_u = mil_low_altitude(c.altitude, p.wind.mil);   % [m] DESIGN: Dryden model of CLAUDE.md rule 1, MIL-F-8785C low-altitude scale at c.altitude (116.1 m)
c.motus_doi = '10.5281/zenodo.1033386';   % DESIGN: measured-wind test data (MoTUS, EPFL urban site, anemometer 7, 20 Hz), so that the test wind is not the filter's own model

% --- control and manoeuvre -------------------------------------------------------------------
c.ctrl_wn = p.proto2d.ctrl.wn;      % [rad/s] DESIGN: position-loop bandwidth, an order below the tilt loop (Phase 2 tuning)
c.ctrl_zeta = p.proto2d.ctrl.zeta;  % [-] DESIGN: position-loop damping, little overshoot (Phase 2 tuning)
c.ctrl_tau_tilt = p.proto2d.ctrl.tau_tilt;   % [s] DESIGN: first-order tilt loop of the 2D model; [CB] give no attitude dynamics
c.ctrl_k_yaw = p.proto2d.ctrl.k_yaw;   % [1/s] DESIGN: heading loop gain, settles a 30 deg/s sweep within a second
c.tilt_max = p.proto2d.ctrl.tilt_max;   % [-] DESIGN: |theta| limit 0.6 (31 deg), headroom for 7 m/s wind plus manoeuvre; [CB] give none
c.yaw_amp = p.yaw.amp;              % [rad] DESIGN: +/-180 deg sweeps, the ERR excitation of PLAN.md
c.yaw_rate = p.yaw.rate;            % [rad/s] DESIGN: 30 deg/s sweep rate (PLAN.md), below typical multicopter yaw-rate limits
c.path_V = 5;                       % [m/s] DESIGN: straight-line ground speed of the WP-R / WP-S path (user, WP1)

% --- IMU: ICM-20689 (current grade G1) -------------------------------------------------------
c.imu.gyro_density = p.imu.gyro.noise_density;   % [rad/s/sqrt(Hz)] SENSOR: [ICM] Table 1, 0.006 deg/s/sqrt(Hz)
c.imu.gyro_bias_bound = p.imu.gyro.bias_bound;   % [rad/s] SENSOR: [ICM] Table 1, initial ZRO tolerance +/-5 deg/s
c.imu.gyro_tempco = p.imu.gyro.temp_coef_bound;  % [rad/s/degC] SENSOR: [ICM] Table 1, ZRO variation +/-0.05 deg/s/degC
c.imu.gyro_scale = p.imu.gyro.scale_bound;       % [-] SENSOR: [ICM] Table 1, scale factor tolerance +/-2%
c.imu.gyro_cross = p.imu.gyro.cross_axis_bound;  % [-] SENSOR: [ICM] Table 1, cross-axis sensitivity +/-2%
c.imu.acc_density = p.imu.acc.noise_density;     % [m/s^2/sqrt(Hz)] SENSOR: [ICM] Table 2, 150 ug/sqrt(Hz)
c.imu.acc_bias_bound = p.imu.acc.bias_bound;     % [m/s^2] SENSOR: [ICM] Table 2, zero-g initial tolerance +/-80 mg
c.imu.acc_tempco = p.imu.acc.temp_coef_bound;    % [m/s^2/degC] SENSOR: [ICM] Table 2, zero-g change +/-0.75 mg/degC
c.imu.acc_scale = p.imu.acc.scale_bound;         % [-] SENSOR: [ICM] Table 2, sensitivity tolerance +/-2%
c.imu.acc_cross = p.imu.acc.cross_axis_bound;    % [-] SENSOR: [ICM] Table 2, cross-axis sensitivity +/-2%
c.imu.dT = p.imu.temp.dT;           % [degC] DESIGN: user 2026-10-13, rate 2 degC per 120 s (amendment 3: from take-off); no published in-flight rate found
c.imu.dT_sat = 30;                  % [degC] DESIGN: saturation of the temperature swing, [PAR] "between +30 C and +60 C during a same use"
c.imu.tempco_std = c.imu.gyro_tempco/sqrt(3);   % [rad/s/degC] SENSOR: computed, std of a uniform draw within the [ICM] Table 1 ZRO variation +/-0.05 deg/s/degC
c.imu.drift_sig_inf = c.imu.tempco_std*c.imu.dT_sat;   % [rad/s] DESIGN: computed, stationary std of the drift (0.866 deg/s): the bias the full in-use swing produces
c.imu.drift_sig_120 = c.imu.tempco_std*c.imu.dT;   % [rad/s] DESIGN: computed, drift std at 120 s after take-off (0.0577 deg/s), the user rate x the [ICM] tempco std
c.imu.drift_tau = -2*120/log(1 - (c.imu.drift_sig_120/c.imu.drift_sig_inf)^2);   % [s] DESIGN: computed, Gauss-Markov time constant reaching drift_sig_120 at 120 s (53 880 s)
c.imu.q_bg = c.imu.drift_sig_inf*sqrt((1 - exp(-2*p.sim.dt_filter/c.imu.drift_tau))/p.sim.dt_filter);   % [rad/s/sqrt(s)] DESIGN: computed, E0 gyro-bias random walk matched to the truth drift (stage 1): q^2 dt = sigma_inf^2 (1 - a^2), the exact per-step variance increment of the Gauss-Markov recursion (9.21e-5)
c.imu.ba_gm_sigma = 0;              % [m/s^2] DESIGN: no in-run accelerometer bias beyond the temperature drift ([ICM] Table 2 zero-g tempco x dT), as before

% --- magnetometer: IST8310 -------------------------------------------------------------------
c.mag.lsb = 0.3;                    % [uT] SENSOR: [IST] Sec. 4.4, resolution 0.3 uT/LSB (no noise density given)
c.mag.sigma_axis = c.mag.lsb/sqrt(12);   % [uT] SENSOR: computed, quantization noise of the [IST] resolution, per axis
c.mag.B = 50;                       % [uT] DESIGN: site field, middle of the WMM total intensity 25-65 uT (as P3D)
c.mag.incl = p.mag.inclination;     % [rad] DESIGN: site inclination 30 deg (as P3D); in 2D only the horizontal field matters
c.mag.heading_quant = c.mag.sigma_axis/(c.mag.B*cos(c.mag.incl));   % [rad] SENSOR: computed, [IST] quantization over the horizontal field (0.115 deg), a lower bound
c.mag.heading_set = [c.mag.heading_quant, 1*d2r, 3*d2r];   % [rad] DESIGN: heading-noise sensitivity {0.115, 1, 3} deg; no sourced multirotor in-flight heading error found
c.mag.heading_noise = c.mag.heading_set(2);   % [rad] DESIGN: main 1 deg, the order of the calibrated, current-corrected errors measured by Silic and Mohseni 2019 (maximum 1.3-3.7 deg, fixed-wing, bench), well above the quantization floor
c.mag.disturbance = 0;              % [rad] DESIGN: no residual hard / soft iron or motor-current error in 2D (P3D models them)

% --- GNSS: u-blox NEO-M8N --------------------------------------------------------------------
c.gnss.cep = 2.5;                   % [m] SENSOR: [UBX] Table 1, horizontal CEP 50%, GPS & GLONASS, 24 h static
c.gnss.sigma_tot = c.gnss.cep/sqrt(2*log(2));   % [m] SENSOR: computed from the [UBX] CEP, per-axis std of a circular Gaussian, CEP = 1.1774 sigma (2.12 m)
c.gnss.white_frac = 0.3;            % [-] DESIGN: white share of the per-axis std; [UBX] does not split it; middle of the P3D range 0-0.5
c.gnss.tau = 60;                    % [s] DESIGN: correlation time of the slow part; [UBX] gives none; PLAN.md and P3D middle value
c.gnss.sigma_h = c.gnss.sigma_tot*sqrt(1 - c.gnss.white_frac^2);   % [m] SENSOR: computed from [UBX] CEP and c.gnss.white_frac, Gauss-Markov part
c.gnss.sigma_white = c.gnss.sigma_tot*c.gnss.white_frac;   % [m] SENSOR: computed from [UBX] CEP and c.gnss.white_frac, white part

% --- barometer: MS5611 (not read by the 2D stack; P3D) ----------------------------------------
c.baro.noise_pa = 1.2;              % [Pa] SENSOR: [MS] resolution 0.012 mbar at OSR 4096 (as P3D)
c.baro.rate = p.baro.rate;          % [Hz] DESIGN: 20 Hz (PLAN.md), within the [MS] conversion time 8.22 ms at OSR 4096

% --- E0 stage 1b states (analysis/staged/stage1b.md; derivation committed before any stage 1b flight)
% F1: coloured accelerometer-model error = drag of the wind above the E0 gust-state bandwidth
% 1/tau_gust, tau_gust = L_u/V, from the Dryden spectra (MIL-F-8785C, L_u in ft -> m); no MoTUS data.
% High band x = L w/V > 1: u (first order) keeps sigma^2/2, v (second order) sigma^2 (1/2 + 1/(2 pi)).
% Time constant: the Gauss-Markov with the band variance and the same w^-2 asymptote.
% Drag map at airspeed V along e: A e = -2 V D2 e, A e_perp = -V D2 e_perp; per body axis,
% averaged over the airspeed direction: var a_i = (D2_ii V/m)^2 (2 s_uh^2 + s_vh^2/2).
c.e0x.V = c.wind_speed;             % [m/s] PLATFORM: computed, [CB] Table III 7.00 m/s, the nominal airspeed of the E0 gust model
c.e0x.sigma_w = c.sigma_u;          % [m/s] DESIGN: Dryden intensity 1.5 m/s of the E0 gust model (PLAN.md middle)
c.e0x.tau_gust = c.L_u/c.e0x.V;     % [s] DESIGN: computed, E0 gust-state time constant L_u/V (16.6 s)
c.e0x.su_h2 = c.e0x.sigma_w^2/2;    % [m^2/s^2] DESIGN: computed, Dryden u variance above 1/tau_gust (first-order spectrum: half)
c.e0x.sv_h2 = c.e0x.sigma_w^2*(1/2 + 1/(2*pi));   % [m^2/s^2] DESIGN: computed, Dryden v variance above 1/tau_gust (0.659 sigma^2)
c.e0x.tau_u = c.e0x.su_h2/c.e0x.sigma_w^2*c.e0x.tau_gust;   % [s] DESIGN: computed, u band: same w^-2 asymptote (8.29 s)
c.e0x.tau_v = 2/3*c.e0x.sv_h2/c.e0x.sigma_w^2*c.e0x.tau_gust;   % [s] DESIGN: computed, v band: same w^-2 asymptote (7.29 s)
c.e0x.w2 = 2*c.e0x.su_h2 + c.e0x.sv_h2/2;   % [m^2/s^2] DESIGN: computed, direction-averaged weight of the drag map (2 s_uh^2 + s_vh^2/2)
c.e0x.ea_sigma = diag(c.D2)*c.e0x.V/c.m*sqrt(c.e0x.w2);   % [m/s^2] DESIGN: computed, F1 stationary std per body axis (0.551, 0.429), [CB] D2 and m
c.e0x.ea_tau = (2*c.e0x.su_h2*c.e0x.tau_u + c.e0x.sv_h2/2*c.e0x.tau_v)/c.e0x.w2;   % [s] DESIGN: computed, F1 time constant, variance-weighted (8.04 s)
% F2: Schmidt consider states, prior std of a uniform +/-2% draw (as the truth draw).
c.e0x.sa_sigma = [c.imu.acc_scale; c.imu.acc_cross; c.imu.acc_cross; c.imu.acc_scale]/sqrt(3);   % [-] SENSOR: computed, [ICM] Table 2 sensitivity and cross-axis +/-2%, order S_xx S_xy S_yx S_yy
c.e0x.sg_sigma = [c.imu.gyro_scale; c.imu.gyro_cross; c.imu.gyro_cross; c.imu.gyro_scale]/sqrt(3);   % [-] SENSOR: computed, [ICM] Table 1 scale factor and cross-axis +/-2%, order S_xx S_xy S_yx S_yy

% --- IMU sensitivity grades ------------------------------------------------------------------
c.grades = {'G1', 'I', 'T'};        % DESIGN: SK8 with the Pixhawk 4 GNSS and magnetometer, only the IMU swapped: ICM-20689, ADIS16448, STIM300 (T hypothetical: no SK8 flies one)
c.d2r = d2r;                        % [rad/deg] NUMERIC: degree
end
