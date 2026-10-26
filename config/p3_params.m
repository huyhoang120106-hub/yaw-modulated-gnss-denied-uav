function p3 = p3_params(p)
%P3_PARAMS Settings of Phase 3D (6-DoF truth, Step 1), p = params_default().
%   Criterion fixed before any result: analysis/decision_criterion_p3d_step1.md.
%   Every value carries SOURCE / ASSUMPTION / NO_SOURCE (PARAM_SOURCE_TAGS).
%   Sources: CB (Chen & Bai, IEEE TAES 62 (2026)), ICM (ICM-20689 DS-000114 rev 2.2),
%   [RU] Rudyk et al., Sensors 20(17):4841, 2020 (G1 gyro bias, as WP-R),
%   [PXi] PX4-SITL_gazebo-classic models/iris/iris.sdf.jinja (main, read 2026-10-26),
%   MIL (MIL-F-8785C low-altitude Dryden), PLAN.md.
%   Platforms: p3.plat(1) SK8 (main), p3.plat(2) Iris. Rotor order: front-right,
%   back-left, front-left, back-right (as PX4); positions in body FRD.
d2r = pi/180;                       % [rad/deg] SOURCE: definition of the degree

% --- SK8 (main) ----------------------------------------------------------------------
sk.name = 'SK8';                    % SOURCE: CB Table II
sk.m = p.uav.m;                     % [kg] SOURCE: CB Table II (params_default)
sk.J = p.uav.J;                     % [kg m^2] SOURCE: computed, params_default frame geometry (ASSUMPTION there)
sk.r = p.uav.arm/sqrt(2)*[1 -1 1 -1; 1 -1 -1 1; 0 0 0 0];   % [m] ASSUMPTION: X frame, arm = CB motor-to-motor / 2, rotors at 45 deg (PX4 order)
sk.s = [1 1 -1 -1];                 % [-] ASSUMPTION: turning directions as PX4 quad X (+1 = counter-clockwise from above)
sk.w_hover = 450;                   % [rad/s] NO_SOURCE: CB give a PWM thrust model only; assumed hover rotor speed
sk.kT = sk.m*p.g/(4*sk.w_hover^2);  % [N/(rad/s)^2] SOURCE: computed, 4 kT w_hover^2 = m g
sk.kQ = 0.016*sk.kT;                % [N m/(rad/s)^2] NO_SOURCE: assumed moment constant 0.016 m
sk.tau_up = 0.05;                   % [s] NO_SOURCE: assumed motor time constant (spin-up)
sk.tau_down = 0.05;                 % [s] NO_SOURCE: assumed motor time constant (spin-down)
sk.w_max = 1.6*sk.w_hover;          % [rad/s] NO_SOURCE: assumed maximum rotor speed (thrust-to-weight 2.6)
sk.d0 = p.drag.d0;                  % [N] SOURCE: CB Sec. IV-B (params_default)
sk.D1 = p.drag.D1;                  % [N s/m] SOURCE: CB Sec. IV-B quadratic fit, D1 = 0 (params_default, user decision)
sk.D2 = p.drag.D2;                  % [N s^2/m^2] SOURCE: CB Sec. IV-B quadratic fit (params_default)

% --- Iris (second platform) ---------------------------------------------------------
ir.name = 'Iris';                   % SOURCE: [PXi]
ir.m = 1.5 + 0.015 + 4*0.005 + 0.015;   % [kg] SOURCE: [PXi] base_link 1.5 + imu_link 0.015 + 4 rotors 0.005, gps 0.015 (as WP1b-sourced)
ir.J = diag([0.029125 0.029125 0.055225]);   % [kg m^2] SOURCE: [PXi] base_link inertia
ir.r = [0.13 -0.13 0.13 -0.13; 0.22 -0.20 -0.22 0.20; 0 0 0 0];   % [m] SOURCE: [PXi] rotor_0..3 poses (x, y FLU -> FRD); z offset 0.023 m neglected (ASSUMPTION)
ir.s = [1 1 -1 -1];                 % [-] SOURCE: [PXi] rotor_0, 1 ccw; rotor_2, 3 cw
ir.kT = 5.84e-06;                   % [N/(rad/s)^2] SOURCE: [PXi] motorConstant
ir.kQ = 0.06*ir.kT;                 % [N m/(rad/s)^2] SOURCE: [PXi] momentConstant 0.06 m
ir.tau_up = 0.0125;                 % [s] SOURCE: [PXi] timeConstantUp
ir.tau_down = 0.025;                % [s] SOURCE: [PXi] timeConstantDown
ir.w_max = 1100;                    % [rad/s] SOURCE: [PXi] maxRotVelocity
ir.w_hover = sqrt(ir.m*p.g/(4*ir.kT));   % [rad/s] SOURCE: computed, 4 kT w^2 = m g (nominal, equal rotors)
ir.d0 = zeros(3, 1);                % [N] SOURCE: [PXi] gazebo_motor_model, no constant drag (as WP1b-sourced)
ir.D1 = 4*ir.w_hover*0.000175*diag([1 1 0]);   % [N s/m] SOURCE: [PXi] rotorDragCoefficient 0.000175 x 4 rotors x hover speed (as WP1b-sourced)
ir.D2 = zeros(3);                   % [N s^2/m^2] SOURCE: [PXi], no quadratic body drag
p3.plat = [orderfields(sk), orderfields(ir)];   % SOURCE: user, SK8 (main) + Iris

% --- wind: mean + Dryden MIL-F-8785C low altitude, 3 axes --------------------------------
h = p.wind.altitude;                % [m] SOURCE: computed, params_default (PLAN.md 20 m)
p3.wind.mean = p.wind.mean_speed*[cos(p.wind.mean_dir); sin(p.wind.mean_dir); 0];   % [m/s] SOURCE: computed, params_default mean wind (CB Table III speed)
p3.wind.sigma_u = p.wind.sigma_u;   % [m/s] SOURCE: computed, params_default (PLAN.md)
p3.wind.sigma_v = p3.wind.sigma_u;  % [m/s] SOURCE: MIL, low altitude sigma_v = sigma_u
p3.wind.sigma_w = p3.wind.sigma_u*(0.177 + 0.000823*h)^0.4;   % [m/s] SOURCE: MIL, sigma_u/sigma_w = 1/(0.177 + 0.000823 h)^0.4
p3.wind.L_u = p.wind.L_u;           % [m] SOURCE: computed, MIL L_u = h/(0.177 + 0.000823 h)^1.2 (params_default)
p3.wind.L_v = p.wind.L_u;           % [m] SOURCE: MIL, L_v = L_u
p3.wind.L_w = h;                    % [m] SOURCE: MIL, L_w = h
p3.wind.V_min = p.wind.V_min;       % [m/s] SOURCE: computed, params_default (PLAN.md V_min)
p3.wind.V_rel_step = 0.01;          % [-] ASSUMPTION: numerical, gust discretization recomputed when V changes by 1%

% --- IMU (ICM-20689, level G1 as WP-R) -----------------------------------------------------
p3.imu.bg_gm_sigma = 0.002449*d2r;  % [rad/s] SOURCE: [RU] bias instability B_Z (G1, as WP-R)
p3.imu.bg_gm_tau = 100;             % [s] SOURCE: [RU] flat region 20-150 s (G1, as WP-R)
p3.imu.gyro_thermal = 0;            % [-] SOURCE: user, G1 = compensated gyro (as WP-R)
p3.imu.t_warm = 600;                % [s] ASSUMPTION: accelerometer temperature rises by p.imu.temp.dT over the first 600 s of flight

% --- magnetometer (unit field) ---------------------------------------------------------------
p3.mag.sigma = p.mag.heading_noise*cos(p.mag.inclination);   % [-] ASSUMPTION: per-axis noise giving the 0.5 deg heading noise (as WP-S Part B)
p3.mag.soft_bound = 0.02;           % [-] NO_SOURCE: soft-iron residual after calibration, symmetric entries uniform +/-0.02
p3.mag.hard_bound = 0.02;           % [-] NO_SOURCE: hard-iron residual after calibration, components uniform +/-0.02 |B|
p3.mag.mc_max = 0.03;               % [-] NO_SOURCE: motor-current field at hover, magnitude uniform in [0, 0.03] |B|, random direction

% --- barometer, motor speeds, GNSS, loss -------------------------------------------------------
p3.baro.rate = p.baro.rate;         % [Hz] SOURCE: computed, params_default (PLAN.md)
p3.baro.noise = p.baro.noise;       % [m] SOURCE: computed, params_default (PLAN.md 0.3 m)
p3.motor.noise_rel = 0.005;         % [-] NO_SOURCE: rotor-speed telemetry noise, 0.5% of the hover speed
p3.gnss.vert_factor = 1.5;          % [-] ASSUMPTION: vertical GNSS error 1.5 x horizontal (GM and white)
p3.loss.range = [120 600];          % [s] SOURCE: user (WP-S), t_loss uniform in [120, 600] s
p3.loss.outage = p.outage.duration; % [s] SOURCE: computed, 120 s flown after t_loss (params_default)

% --- Step 1 checks (criterion) -----------------------------------------------------------------
c.trim_tol = 1e-9;                  % [-] SOURCE: criterion file, |v'| + |w'| at the still-air trim
c.trim_wind_tol = 1e-6;             % [-] SOURCE: criterion file, the same in a 7 m/s mean wind
c.w_frac_max = 0.9;                 % [-] SOURCE: criterion file, trim rotor speeds below 0.9 w_max
c.hold_T = 10;                      % [s] SOURCE: criterion file, open-loop hold from the trim
c.hold_dp = 1e-6;                   % [m] SOURCE: criterion file
c.hold_datt = 1e-9;                 % [rad] SOURCE: criterion file
c.psd_V = [p.wind.V_min 7];         % [m/s] SOURCE: criterion file, Dryden test speeds
c.psd_runs = 20;                    % [-] SOURCE: criterion file (amended), independent runs
c.psd_nseg = 10.5;                  % [-] SOURCE: criterion file (amended), run length in segments
c.psd_fs_mult = 20;                  % [-] SOURCE: criterion file (amended), sample rate 20 f_hi
c.psd_seg_fc = 100;                 % [-] SOURCE: criterion file (amended), Welch segment 100/f_c (Hann, 50% overlap)
c.psd_bands = 8;                    % [-] SOURCE: criterion file, log bands between 0.1 f_c and min(10 f_c, 1 Hz)
c.psd_f_hi = 1;                     % [Hz] SOURCE: criterion file
c.psd_tol = 0.10;                   % [-] SOURCE: criterion file (PLAN.md P3, +/-10%)
c.psd_seed = 80901;                 % [-] ASSUMPTION: seed of the Dryden check (stream per axis and speed: seed + 10 axis + speed index)
c.sens_seeds = 80001:80020;         % [-] SOURCE: criterion file, sensor-statistics seeds
c.sens_T = 600;                     % [s] SOURCE: criterion file
c.white_tol = 0.05;                 % [-] SOURCE: criterion file
c.gm_std_tol = 0.15;                % [-] SOURCE: criterion file
c.gm_tau_tol = 0.25;                % [-] SOURCE: criterion file
c.gnss_white_tol = 0.10;            % [-] SOURCE: criterion file
c.loss_seeds = 80001:80200;         % [-] SOURCE: criterion file, t_loss distribution seeds
c.ks_crit = 1.36;                   % [-] SOURCE: Kolmogorov-Smirnov 5% critical value x sqrt(n)
p3.check = c;                       % SOURCE: computed, Step 1 checks
end
