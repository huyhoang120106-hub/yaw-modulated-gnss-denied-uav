function p3 = p3_params(p)
%P3_PARAMS Settings of Phase 3D (6-DoF truth, Step 1), p = params_default().
%   Criterion: analysis/decision_criterion_p3d_step1.md (amendment 3). CLAUDE.md: no
%   unsourced single value. Every value carries one class tag (P3_PARAM_CLASSES):
%     SOURCE:   sourced, or computed from sourced values
%     STATE:    estimated by the filter; the truth is drawn per run from the stated prior
%     RANGE:    reported sensitivity range (field .range); runs use its middle value
%     NUMERIC:  numerical setting;  CHECK: threshold of the criterion
%   Sources: CB (Chen & Bai, IEEE TAES 62 (2026)), ICM (ICM-20689 DS-000114 rev 2.2),
%   [RU] Rudyk et al., Sensors 20(17):4841, 2020 (G1 gyro bias, as WP-R),
%   [PXi] PX4-SITL_gazebo-classic models/iris/iris.sdf.jinja (main, read 2026-10-26),
%   [PXs] PX4-SITL_gazebo-classic src/gazebo_gps_plugin (main, read 2026-10-26),
%   [IST] iSentek IST8310 datasheet v1.5 (Pixhawk 4 magnetometer), Sec. 4.4,
%   [MS] TE MS5611-01BA03 datasheet 06/2017 (Pixhawk 4 barometer), technical data,
%   [APd] ArduPilot docs "Advanced Compass Setup" (read 2026-10-26),
%   [APc] ArduPilot master: ArduCopter/compassmot.cpp, AP_Compass/CompassCalibrator.cpp,
%         AP_Compass/AP_Compass.cpp (read 2026-10-26),
%   [WMM] NOAA NCEI World Magnetic Model: total intensity 25,000-65,000 nT,
%   [ISA] ISO 2533 standard atmosphere, MIL (MIL-F-8785C low-altitude Dryden), PLAN.md.
%   [TM] T-Motor MN505-S KV320 test data, store.tmotor.com goods.php?id=698 (read
%        2026-10-27): propeller P20*6, 24 V, throttle 40-100%,
%   [UBX] u-blox NEO-M8 data sheet UBX-15031086 R14 (30-Sep-2025), Table 1.
%   Platforms p3.plat: SK8-X (main), SK8-+ (layout range), Iris. Rotor thrust, torque and
%   current: P3_ROTOR; throttle to rotor speed: P3_THROTTLE.
d2r = pi/180;                       % SOURCE: definition of the degree [rad/deg]

% --- SK8 airframe (CB Table II) with the Pixhawk 4 sensor suite ----------------------------------
% CB flew a Cube Orange with a Here2 GPS; the sensors here are the Pixhawk 4 suite (user).
% Rotors: T-Motor MN505-S KV320 bench table [TM] at 24 V, propeller P20*6 = the closest
% 20-inch propeller (CB use MF2009, 20.4 in x 7.3 in; [TM] has no MF2009 row).
p3.sk8.thrust_poly = p.thrust.poly; % [N] SOURCE: CB eq. (30), the paper's hover fit; cited only, not used (normalization not published)
p3.sk8.thrust_err_range = [0 0.05 0.10];   % [-] RANGE: user, thrust-model error 0, 5, 10% (CB report no fit residual; reported separately)
p3.sk8.J_range = [0.7 1 1.3];       % [-] RANGE: user, J x (1 +/- 30%) on the frame-geometry estimate (params_default)
p3.sk8.layouts = {'X', '+'};        % [-] RANGE: user, CB do not state the layout; X = 1.0414 m diagonal, + = 1.0414 m opposite motors
p3.sk8.tau_up_range = [0.0125 0.05 0.1];   % [s] RANGE: user (not published); lower end the [PXi] Iris value
tb.u = [40:2:70, 75 80 90 100]/100; % [-] SOURCE: [TM] throttle column
tb.T = [1068 1151 1264 1357 1454 1543 1666 1804 1975 2082 2178 2311 2486 2659 2765 2921 3376 3767 4514 5372]*1e-3*p.g;   % [N] SOURCE: [TM] thrust column [g], P20*6, 24 V (gram-force x g)
tb.Q = [0.16 0.17 0.20 0.22 0.24 0.26 0.29 0.32 0.35 0.38 0.41 0.44 0.47 0.51 0.53 0.57 0.65 0.73 0.91 1.10];   % [N m] SOURCE: [TM] torque column, P20*6, 24 V
tb.I = [4.10 4.50 5.10 5.60 6.10 6.80 7.50 8.40 9.30 10.10 11.00 12.00 13.00 14.20 15.30 16.30 19.40 22.70 29.70 38.50];   % [A] SOURCE: [TM] current column, P20*6, 24 V
tb.w = [2729 2828 2947 3069 3189 3286 3410 3559 3705 3818 3938 4050 4151 4308 4407 4611 4973 5230 5698 6276]*pi/30;   % [rad/s] SOURCE: [TM] RPM column, P20*6, 24 V
sk.name = 'SK8-X';                  % SOURCE: CB Table II airframe, layout X (first entry of the layout range)
sk.m = p.uav.m;                     % [kg] SOURCE: CB Table II (params_default)
sk.J = p.uav.J*p3.sk8.J_range(2);   % [kg m^2] SOURCE: computed, frame-geometry estimate (params_default, user 2026-10-13) x middle of J_range; same for X and + (90-degree symmetric point masses)
a = p.uav.motor_to_motor/2;         % [m] SOURCE: CB Table II motor-to-motor 1.0414 m / 2 (arm, X and + alike)
sk.r = [a -a a -a; a -a -a a; 0 0 0 0]/sqrt(2);   % [m] SOURCE: computed, X: PX4 quad X rotor order (front-right, back-left, front-left, back-right), FRD; height not used by the model (NUMERIC)
sk.s = [1 1 -1 -1];                 % [-] SOURCE: PX4 quad X mixer, rotors 1, 2 ccw; 3, 4 cw (+1 = counter-clockwise from above)
sk.kT = [];                         % SOURCE: table platform, thrust from [TM] (field kept for the platform array)
sk.kQ = [];                         % SOURCE: table platform, torque from [TM]
sk.tab = tb;                        % SOURCE: [TM] rotor table above
sk.tau_up = p3.sk8.tau_up_range(2); % [s] SOURCE: computed, middle of the range
sk.tau_down = 2*sk.tau_up;          % [s] SOURCE: [PXi] ratio timeConstantDown / timeConstantUp = 2 (Iris)
sk.w_max = tb.w(end);               % [rad/s] SOURCE: [TM] RPM at 100% throttle
sk.w_hover = interp1(tb.T, tb.w, sk.m*p.g/4);   % [rad/s] SOURCE: computed, [TM] speed of thrust m g / 4
sk.d0 = zeros(3, 1);                % [N] SOURCE: user decision 2026-10-13, d0 = 0
sk.D1 = zeros(3);                   % [N s/m] SOURCE: user decision 2026-10-13, D1 = 0 (CB quadratic)
sk.D2 = p.drag.D2;                  % [N s^2/m^2] SOURCE: CB Sec. IV-B quadratic fit (params_default)
sp = sk;
sp.name = 'SK8-+';                  % SOURCE: CB Table II airframe, layout + (second entry of the layout range)
sp.r = [0 0 a -a; a -a 0 0; 0 0 0 0];   % [m] SOURCE: computed, +: PX4 quad + rotor order (right, left, front, back), FRD
sp.s = [1 1 -1 -1];                 % [-] SOURCE: PX4 quad + mixer, rotors 1, 2 ccw; 3, 4 cw

% --- Iris ------------------------------------------------------------------------------------------
ir.name = 'Iris';                   % SOURCE: [PXi]
ir.tab = [];                        % SOURCE: [PXi] thrust kT w^2 (no table)
ir.m = 1.5 + 0.015 + 4*0.005 + 0.015;   % [kg] SOURCE: [PXi] base_link 1.5 + imu_link 0.015 + 4 rotors 0.005, gps 0.015
ir.J = diag([0.029125 0.029125 0.055225]);   % [kg m^2] SOURCE: [PXi] base_link inertia
ir.r = [0.13 -0.13 0.13 -0.13; 0.22 -0.20 -0.22 0.20; -0.023 -0.023 -0.023 -0.023];   % [m] SOURCE: [PXi] rotor_0..3 poses, FLU -> FRD
ir.s = [1 1 -1 -1];                 % [-] SOURCE: [PXi] rotor_0, 1 ccw; rotor_2, 3 cw (+1 = counter-clockwise from above)
ir.kT = 5.84e-06;                   % [N/(rad/s)^2] SOURCE: [PXi] motorConstant
ir.kQ = 0.06*ir.kT;                 % [N m/(rad/s)^2] SOURCE: [PXi] momentConstant 0.06 m
ir.tau_up = 0.0125;                 % [s] SOURCE: [PXi] timeConstantUp
ir.tau_down = 0.025;                % [s] SOURCE: [PXi] timeConstantDown
ir.w_max = 1100;                    % [rad/s] SOURCE: [PXi] maxRotVelocity
ir.w_hover = sqrt(ir.m*p.g/(4*ir.kT));   % [rad/s] SOURCE: computed, 4 kT w^2 = m g (equal rotors)
ir.d0 = zeros(3, 1);                % [N] SOURCE: [PXi] gazebo_motor_model, no constant drag
ir.D1 = 4*ir.w_hover*0.000175*diag([1 1 0]);   % [N s/m] SOURCE: [PXi] rotorDragCoefficient 0.000175 x 4 rotors x hover speed
ir.D2 = zeros(3);                   % [N s^2/m^2] SOURCE: [PXi], no quadratic body drag
p3.plat = [orderfields(sk), orderfields(sp), orderfields(ir)];   % SOURCE: computed, platforms (SK8-X main, SK8-+, Iris)

% --- wind: mean + Dryden MIL-F-8785C low altitude, 3 axes -----------------------------------
p3.wind.speed_range = [6.13 7.00 8.49];   % [m/s] RANGE: CB Table III, calibration 7.00, tests 6.13-8.49
p3.wind.dir_range = [0 30 90]*d2r;  % [rad] RANGE: direction the wind blows toward, from North (heading North)
p3.wind.sigma_u_range = [0.5 1.5 3];   % [m/s] RANGE: PLAN.md sweep 0.5-3 (1.5 default)
p3.wind.altitude_range = [10 20 50];   % [m] RANGE: PLAN.md sweep 10-50 (20 default)
p3.wind.V_min_range = [1 2 4];      % [m/s] RANGE: floor of the Dryden convection speed (PLAN.md 2)
p3.wind.mil = p.wind.mil;           % SOURCE: MIL-F-8785C formula constants (params_default)
p3 = p3_wind_case(p3, [2 2 2 2 2]);   % SOURCE: computed, middle values of the wind ranges (P3_WIND_CASE)
p3.wind.V_rel_step = 0.01;          % [-] NUMERIC: gust discretization recomputed when V changes by 1%

% --- IMU (ICM-20689, level G1 as WP-R) -----------------------------------------------------------
p3.imu.bg_gm_sigma = 0.002449*d2r;  % [rad/s] SOURCE: [RU] bias instability B_Z (G1, as WP-R)
p3.imu.bg_gm_tau = 100;             % [s] SOURCE: [RU] flat region 20-150 s (G1, as WP-R)
p3.imu.gyro_thermal = 0;            % [-] SOURCE: user, G1 = compensated gyro (as WP-R)
p3.imu.dT_range = [0 2 5];          % [degC] RANGE: user sweep 0-5 (default 2), linear over the flight
p3.imu.dT = p3.imu.dT_range(2);     % [degC] SOURCE: computed, middle of the range

% --- magnetometer (Pixhawk 4 IST8310), field in uT ---------------------------------------------
p3.mag.B_range = [25 50 65];        % [uT] RANGE: [WMM] total intensity 25,000-65,000 nT
p3.mag.incl_range = [0 30 60]*d2r;  % [rad] RANGE: inclination (declination 0)
p3.mag.B = p3.mag.B_range(2);       % [uT] SOURCE: computed, middle of the range
p3.mag.incl = p3.mag.incl_range(2); % [rad] SOURCE: computed, middle of the range
p3.mag.B_ned = p3.mag.B*[cos(p3.mag.incl); 0; sin(p3.mag.incl)];   % [uT] SOURCE: computed from B and incl
p3.mag.rate = 200;                  % [Hz] SOURCE: [IST] maximum ODR 200 Hz
p3.mag.lsb = 0.3;                   % [uT] SOURCE: [IST] resolution RESO 0.3 uT/LSB (no noise density given: quantization only)
p3.mag.range = [1600; 1600; 2500];  % [uT] SOURCE: [IST] dynamic range +/-1600 (x, y), +/-2500 (z)
p3.mag.hard_true = 60;              % [uT] STATE: truth hard iron uniform +/-60 uT per axis ([APd] offsets above 600 mGauss indicate interference)
p3.mag.hard_prior = 180;            % [uT] STATE: filter prior bound, [APc] COMPASS_OFFS_MAX default 1800 mGauss
p3.mag.soft_range = [0 0.05 0.2];   % [-] RANGE: truth soft iron I + S, S symmetric, entries uniform within +/- the level
p3.mag.soft = p3.mag.soft_range(2); % [-] SOURCE: computed, middle of the range
p3.mag.soft_prior_diag = [0.2 5];   % [-] STATE: filter prior, [APc] CompassCalibrator diagonal acceptance (0.2, 5)
p3.mag.soft_prior_offdiag = 1;      % [-] STATE: filter prior, [APc] CompassCalibrator |off-diagonal| < 1
p3.mag.mc_frac = [0.30 0.60];       % [-] STATE: |k_mc| / |B| at full current (SK8: [TM] 100% current; Iris: w_max), main 30% and stress 60% (user; [APd] < 30% acceptable, 31-60% grey zone; [APc] compassmot.cpp interference %)
p3.mag.mc_case = 1;                 % [-] SOURCE: computed, index into mc_frac (1 = main)

% --- barometer (Pixhawk 4 MS5611), GNSS, loss ----------------------------------------------------
p3.baro.rate = p.baro.rate;         % [Hz] SOURCE: PLAN.md 20 Hz ([MS] conversion 8.22 ms at OSR 4096)
p3.baro.noise_pa = 1.2;             % [Pa] SOURCE: [MS] resolution 0.012 mbar at OSR 4096
p3.baro.bias_pa = 150;              % [Pa] STATE: truth uniform +/-1.5 mbar ([MS] accuracy 25 degC, 750 mbar)
p3.baro.rho = 1.225;                % [kg/m^3] SOURCE: [ISA] sea-level density (pressure to height)
p3.gnss.rate = p.gnss.rate;         % [Hz] SOURCE: CB Table II; [UBX] NEO-M8N maximum 5 Hz (GPS & GLONASS); [PXs] 5
p3.gnss.cep_range = [2.0 2.5];      % [m] RANGE: [UBX] Table 1 horizontal accuracy CEP 50%, with SBAS 2.0, GPS & GLONASS 2.5 (24 h static)
p3.gnss.cep = p3.gnss.cep_range(2); % [m] SOURCE: [UBX] 2.5 m CEP (GPS & GLONASS), upper value of the range
p3.gnss.sigma_tot = p3.gnss.cep/sqrt(2*log(2));   % [m] SOURCE: computed, per-axis std of a circular Gaussian, CEP = 1.1774 sigma
p3.gnss.wfrac_range = [0 0.3 0.5];  % [-] RANGE: white share of the per-axis std (the data sheet does not split it)
p3.gnss.tau_range = [12 60 300];    % [s] RANGE: correlation time (PLAN.md and [PXs] gps_corellation_time_ 60)
p3.gnss.vert_range = [1 1.5 2];     % [-] RANGE: vertical / horizontal error ([UBX] gives no vertical accuracy)
p3.gnss.sigma_h = p3.gnss.sigma_tot*sqrt(1 - p3.gnss.wfrac_range(2)^2);   % [m] SOURCE: computed, Gauss-Markov part at the middle white share
p3.gnss.tau = p3.gnss.tau_range(2); % [s] SOURCE: computed, middle of the range
p3.gnss.white = p3.gnss.sigma_tot*p3.gnss.wfrac_range(2);   % [m] SOURCE: computed, white part at the middle white share
p3.gnss.vert = p3.gnss.vert_range(2);       % [-] SOURCE: computed, middle of the range
p3.loss.range = [120 600];          % [s] SOURCE: user (WP-S), t_loss uniform in [120, 600] s
p3.loss.outage_range = [30 120 300];   % [s] RANGE: PLAN.md sweep 30-300 (120 default)
p3.loss.outage = p3.loss.outage_range(2);   % [s] SOURCE: computed, middle of the range

% --- Step 1 checks (criterion) -----------------------------------------------------------------
c.trim_tol = 1e-9;                  % [-] CHECK: |v'| + |w'| at the still-air trim
c.trim_wind_tol = 1e-6;             % [-] CHECK: the same in the mean wind
c.w_frac_max = 0.9;                 % [-] CHECK: trim rotor speeds below 0.9 w_max
c.hold_T = 10;                      % [s] CHECK: open-loop hold from the trim
c.hold_dp = 1e-6;                   % [m] CHECK
c.hold_datt = 1e-9;                 % [rad] CHECK
c.psd_V = [2 7];                    % [m/s] CHECK: Dryden test speeds
c.psd_runs = 20;                    % [-] CHECK: independent runs
c.psd_nseg = 10.5;                  % [-] CHECK: run length in segments
c.psd_fs_mult = 20;                 % [-] CHECK: sample rate 20 f_hi
c.psd_seg_fc = 100;                 % [-] CHECK: Welch segment 100/f_c (Hann, 50% overlap)
c.psd_bands = 8;                    % [-] CHECK: log bands between 0.1 f_c and min(10 f_c, 1 Hz)
c.psd_f_hi = 1;                     % [Hz] CHECK
c.psd_tol = 0.10;                   % [-] CHECK: PLAN.md P3, +/-10%
c.psd_seed = 80901;                 % [-] NUMERIC: seed of the Dryden check (seed + 10 axis + speed index)
c.sens_seeds = 80001:80020;         % [-] CHECK: sensor-statistics seeds
c.sens_T = 600;                     % [s] CHECK
c.white_tol = 0.05;                 % [-] CHECK
c.gm_std_tol = 0.15;                % [-] CHECK
c.gm_tau_tol = 0.25;                % [-] CHECK
c.gnss_white_tol = 0.10;            % [-] CHECK
c.mc_tol = 0.01;                    % [-] CHECK: k_mc recovered to 1% of |k_mc|
c.loss_seeds = 80001:80200;         % [-] CHECK: t_loss distribution seeds
c.ks_crit = 1.36;                   % [-] CHECK: Kolmogorov-Smirnov 5% critical value x sqrt(n)
p3.check = c;                       % SOURCE: computed, Step 1 checks
end
