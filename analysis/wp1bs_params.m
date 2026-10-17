function s = wp1bs_params(p)
%WP1BS_PARAMS Sourced settings of WP1b-sourced (IMU levels, platforms, uplink coherence, UWB).
%   s = WP1BS_PARAMS(p), p = params_default(). Same criterion as WP1b
%   (analysis/decision_criterion_wp1b.md, unchanged); s.w = WP1B_PARAMS(p).
%   Every value cites its source; each IMU level and each platform takes all its
%   values from ONE source (never mixed). Sources checked in this session:
%     [RS]   ethz-asl/rotors_simulator @ cd813b7a8c375d677352aa20ad20047feb661126,
%            rotors_gazebo_plugins/include/rotors_gazebo_plugins/gazebo_imu_plugin.h
%            (kDefaultAdis*: ADIS16448 defaults) and src/gazebo_imu_plugin.cpp
%            (constant turn-on bias + Gauss-Markov bias from zero)
%     [PXo]  PX4/PX4-SITL_gazebo-classic @ 75781141185afed83204d97403e49e932cd3c6be,
%            include/gazebo_imu_plugin.h: the same ADIS16448 defaults (last commit
%            before 70683dc, 2025-03-06, "updated imu noise model to match IIM42653")
%     [PXh]  PX4/PX4-SITL_gazebo-classic @ 807b67bb3007113ea52fd36ec2cefae4a5fa3f85
%            (head, 2026-07-15): models/iris/iris.sdf.jinja (mass, inertia, motor
%            constants, rotor drag) and src/gazebo_motor_model.cpp (rotor drag
%            F = -|omega| c_d v_perp, per rotor)
%     [RU]   Rudyk et al., Sensors 20(17):4841, 2020, doi:10.3390/s20174841, MPU-6050
%            Allan deviation: B_X = 0.00239, B_Y = 0.001277, B_Z = 0.002449 deg/s,
%            flat region tau = 20-150 s; 1 h stationary at (22 +/- 3) degC (not
%            stated as temperature-controlled)
%     [ICM]  ICM-20689 DS-000114 rev. 2.2 (config/params_default.m)
%     [IEC]  IEC 61400-1 Ed. 3, Annex B (Kaimal model) coherence
%            exp(-a sqrt((r f/U)^2 + (b r/Lc)^2)), a = 12, b = 0.12,
%            Lc = 8.1 Lambda_1, Lambda_1 = 0.7 min(60 m, z): values as given by the
%            user (the standard is not open; not re-read in this session)
%     [HA18] Hattenberger, "Precision Landing for Fixed-wing UAV using Ultra-Wide-Band
%            Ranging", IMAV 2018, paper 30 (DW1000M: datasheet accuracy 10 cm, about
%            200 m line of sight; measured static std 0.026 m; in flight valid to
%            about 160 m, 6.9 Hz with 3 anchors)
%     [HA22] Hattenberger, Bronz, Condomines, "Evaluation of drag coefficient for a
%            quadrotor model", IMAV 2022, paper 4 (extended in IJMAV 15, 2023,
%            doi:10.1177/17568293221148378): |D| = k Va, k = 0.105 + 0.087 m
%            (Fig. 6, masses 0.547-1.067 kg), linear between 2 and 9 m/s
d2r = pi/180;                       % [rad/deg] SOURCE: definition of the degree
s.w = wp1b_params(p);               % SOURCE: computed, WP1b settings (criterion unchanged)
b = s.w.b;                          % SOURCE: computed, short name
b.acc_model_sigma2_dt = p.proto2d.est.acc_model_sigma^2*p.sim.dt_filter;   % [m^2/s^3] SOURCE: computed, Phase 2 accelerometer model error per sample (estimator ASSUMPTION, kept for every IMU level as in WP1)
s.w.b = b;                          % SOURCE: computed, WP1 settings with that term

% --- IMU levels ----------------------------------------------------------------------
% Fields: gyro_density [rad/s/sqrt(Hz)], q_bg (random walk of the constant bias)
% [rad/s/sqrt(s)], bg_gm_q (driving PSD of the Gauss-Markov bias) [rad^2/s^3],
% bg_gm_tau [s], bg_gm_sig0 (Gauss-Markov std at t = 0) [rad/s], sig0_bg (turn-on
% bias std) [rad/s]; the same for the accelerometer (acc_noise, q_ba, ba_gm_*,
% sig0_ba). The accelerometer white error keeps the Phase 2 filter model term
% e.acc_model_sigma (an estimator-model ASSUMPTION, not an IMU value), as in WP1.
g0.name = 'G0';                     % SOURCE: user, MAIN level
g0.desc = 'RotorS / PX4 SITL ADIS16448 defaults';   % SOURCE: [RS], [PXo]
g0.gyro_density = 2*35/3600/180*pi; % [rad/s/sqrt(Hz)] SOURCE: [RS] kDefaultAdisGyroscopeNoiseDensity (= [PXo])
g0.q_bg = 0;                        % [rad/s/sqrt(s)] SOURCE: [RS], no thermal random walk in the plugin
g0.bg_gm_q = (2*4/3600/180*pi)^2;   % [rad^2/s^3] SOURCE: [RS] kDefaultAdisGyroscopeRandomWalk, squared (driving PSD of the bias process)
g0.bg_gm_tau = 1.0e+3;              % [s] SOURCE: [RS] kDefaultAdisGyroscopeBiasCorrelationTime
g0.bg_gm_sig0 = 0;                  % [rad/s] SOURCE: [RS] gazebo_imu_plugin.cpp, gyroscope_bias_.setZero() at start
g0.sig0_bg = 0.5/180*pi;            % [rad/s] SOURCE: [RS] kDefaultAdisGyroscopeTurnOnBiasSigma
g0.acc_noise = 2*2.0e-3;            % [m/s^2/sqrt(Hz)] SOURCE: [RS] kDefaultAdisAccelerometerNoiseDensity
g0.q_ba = 0;                        % [m/s^2/sqrt(s)] SOURCE: [RS], no thermal random walk in the plugin
g0.ba_gm_q = (2*3.0e-3)^2;          % [m^2/s^5] SOURCE: [RS] kDefaultAdisAccelerometerRandomWalk, squared
g0.ba_gm_tau = 300;                 % [s] SOURCE: [RS] kDefaultAdisAccelerometerBiasCorrelationTime
g0.ba_gm_sig0 = 0;                  % [m/s^2] SOURCE: [RS] accelerometer_bias_.setZero() at start
g0.sig0_ba = 20.0e-3*9.8*[1; 1; 1]; % [m/s^2] SOURCE: [RS] kDefaultAdisAccelerometerTurnOnBiasSigma

g1 = g0;                            % SOURCE: computed, fields replaced below
g1.name = 'G1';                     % SOURCE: user, BEST level
g1.desc = 'MPU-6050 Allan bias instability (PROXY for ICM-20689)';   % SOURCE: [RU]
g1.gyro_density = p.imu.gyro.noise_density;   % [rad/s/sqrt(Hz)] SOURCE: [ICM] Table 1 (user: keep the ICM-20689 white noise)
g1.q_bg = 0;                        % [rad/s/sqrt(s)] SOURCE: user, the Gauss-Markov bias replaces the thermal random walk
g1.bg_gm_tau = 100;                 % [s] SOURCE: [RU] flat region 20-150 s, user value
g1.bg_gm_sig0 = 0.002449*d2r;       % [rad/s] SOURCE: [RU] B_Z = 0.002449 deg/s (worst axis), stationary from the start
g1.bg_gm_q = 2*g1.bg_gm_sig0^2/g1.bg_gm_tau;   % [rad^2/s^3] SOURCE: computed, stationary Gauss-Markov
g1.sig0_bg = b.sig0.bg;             % [rad/s] SOURCE: [ICM] Table 1 initial ZRO tolerance (uniform), as WP1
g1.acc_noise = p.imu.acc.noise_density;   % [m/s^2/sqrt(Hz)] SOURCE: [ICM] Table 2
g1.q_ba = b.q_ba;                   % [m/s^2/sqrt(s)] SOURCE: [ICM] Table 2 temperature coefficient x dT (as WP1; G1 changes the gyro only)
g1.ba_gm_q = 0;                     % [m^2/s^5] SOURCE: as WP1, no accelerometer Gauss-Markov bias
g1.ba_gm_tau = 300;                 % [s] SOURCE: computed, unused (ba_gm_q = 0)
g1.ba_gm_sig0 = 0;                  % [m/s^2] SOURCE: computed, unused
g1.sig0_ba = b.sig0.ba;             % [m/s^2] SOURCE: [ICM] Table 2, as WP1
s.g1_tau_sens = [20 150];           % [s] SOURCE: user, [RU] flat region ends

g2 = g1;                            % SOURCE: computed, fields replaced below
g2.name = 'G2';                     % SOURCE: user, WORST level
g2.desc = 'ICM-20689 thermal drift 0.05 deg/s/degC x dT 2 degC (WP1/WP1b model)';   % SOURCE: [ICM], dT ASSUMPTION
g2.q_bg = b.q_bg;                   % [rad/s/sqrt(s)] SOURCE: [ICM] Table 1 x p.imu.temp.dT (dT ASSUMPTION), = WP1
g2.bg_gm_q = 0;                     % [rad^2/s^3] SOURCE: = WP1, no Gauss-Markov bias
g2.bg_gm_sig0 = 0;                  % [rad/s] SOURCE: = WP1
g2.bg_gm_tau = 100;                 % [s] SOURCE: computed, unused
s.imu = [g0, g1, g2];               % SOURCE: user, levels G0 (MAIN), G1 (BEST), G2 (WORST)

% --- platforms -------------------------------------------------------------------------
% Fields: m [kg], d0 (3), D1, D2 (3 x 3, body), inertia (reported only: the CRB model
% takes the gyro as an input, so the inertia does not enter it).
pl1.name = 'P1';                    % SOURCE: user, MAIN platform
pl1.desc = 'SK8 (Chen & Bai, IEEE TAES 62 (2026) 528-537)';   % SOURCE: config/params_default.m
pl1.m = p.uav.m;                    % [kg] SOURCE: config/params_default.m (Chen & Bai)
pl1.d0 = p.drag.d0;                 % [N] SOURCE: config/params_default.m (Chen & Bai)
pl1.D1 = p.drag.D1;                 % [N s/m] SOURCE: config/params_default.m (user decision: D1 = 0)
pl1.D2 = p.drag.D2;                 % [N s^2/m^2] SOURCE: config/params_default.m (Chen & Bai quadratic)
pl1.inertia = 'geometry estimate (ASSUMPTION, +/-30 %); not used by the CRB';   % SOURCE: config/params_default.m

ir.m = 1.5 + 0.015 + 4*0.005 + 0.015;   % [kg] SOURCE: [PXh] iris.sdf.jinja base_link 1.5 + imu_link 0.015 + 4 rotors 0.005, and models/gps/gps.sdf 0.015
ir.kT = 5.84e-06;                   % [N/(rad/s)^2] SOURCE: [PXh] iris.sdf.jinja motorConstant
ir.cd = 0.000175;                   % [N s/m per rad/s] SOURCE: [PXh] iris.sdf.jinja rotorDragCoefficient
ir.w_hover = sqrt(ir.m*p.g/(4*ir.kT));   % [rad/s] SOURCE: computed, hover rotor speed (4 kT w^2 = m g)
pl2.name = 'P2';                    % SOURCE: user
pl2.desc = sprintf('PX4 SITL Iris (rotor drag at hover rotor speed %.0f rad/s)', ir.w_hover);   % SOURCE: [PXh]
pl2.m = ir.m;                       % [kg] SOURCE: [PXh], computed above
pl2.d0 = zeros(3, 1);               % [N] SOURCE: [PXh] gazebo_motor_model.cpp, no constant drag term
pl2.D1 = 4*ir.w_hover*ir.cd*diag([1 1 0]);   % [N s/m] SOURCE: [PXh] gazebo_motor_model.cpp, 4 rotors x |omega| c_d on the air velocity perpendicular to the rotor axis (body z); omega at hover (ASSUMPTION: thrust changes of the manoeuvres change it by a few %)
pl2.D2 = zeros(3);                  % [N s^2/m^2] SOURCE: [PXh], no quadratic body drag in the model
pl2.inertia = 'Ixx = Iyy = 0.029125, Izz = 0.055225 kg m^2 (iris.sdf.jinja); not used by the CRB';   % SOURCE: [PXh]
s.iris = ir;                        % SOURCE: computed, Iris constants

kh = 0.105 + 0.087*1.0;             % [N s/m] SOURCE: [HA22] Fig. 6, k = 0.105 + 0.087 m at m = 1.0 kg
pl3.name = 'P3';                    % SOURCE: user, cross-check of the drag-to-mass ratio only
pl3.desc = 'Hattenberger small quadrotor, 1.0 kg, |D| = k Va (cross-check only)';   % SOURCE: [HA22]
pl3.m = 1.0;                        % [kg] SOURCE: user, inside the [HA22] mass range 0.547-1.067 kg
pl3.d0 = zeros(3, 1);               % [N] SOURCE: [HA22], linear model |D| = k Va
pl3.D1 = kh*eye(3);                 % [N s/m] SOURCE: [HA22] D = -k Va (isotropic as written; only horizontal airspeed was tested)
pl3.D2 = zeros(3);                  % [N s^2/m^2] SOURCE: [HA22], linear model (valid 2-9 m/s)
pl3.inertia = 'not given; not used by the CRB';   % SOURCE: [HA22]
s.plat = [pl1, pl2, pl3];           % SOURCE: user, P1 (MAIN), P2, P3 (cross-check)

% --- uplink coherence ------------------------------------------------------------------------
s.coh_models = {'iec', 'davenport'};   % SOURCE: user, IEC main, Davenport (no offset) optimistic bound
s.iec_a = 12;                       % [-] SOURCE: [IEC]
s.iec_b = 0.12;                     % [-] SOURCE: [IEC]
s.iec_Lc = 5.67*min(60, p.wind.altitude);   % [m] SOURCE: [IEC] 8.1 x 0.7 min(60, z), extrapolated to z = p.wind.altitude (113 m)
s.range = [0 100 300 1000];         % [m] SOURCE: user, as WP1b

% --- UWB ranging (case 7) ---------------------------------------------------------------------
s.uwb_sigma = 0.10;                 % [m] SOURCE: [HA18] DW1000M datasheet accuracy 10 cm (measured static std 0.026 m)
s.uwb_rmax = 200;                   % [m] SOURCE: [HA18] about 200 m in direct line of sight (in flight about 160 m)
s.uwb_rate = 6.9/3;                 % [Hz] SOURCE: [HA18] 6.9 Hz in flight with 3 anchors, i.e. per anchor
s.uwb_every = round(1/(s.uwb_rate*b.dt));   % [-] SOURCE: computed, grid steps between ranges (4, 2.5 Hz)
s.uwb_range = [100 150];            % [m] SOURCE: user (same range as the uplink, 100 m) and 150 m inside the [HA18] in-flight 160 m
s.uwb_dir = [0; 1];                 % [-] ASSUMPTION: anchor East of the position at t_loss (across the North paths), on the ground

% --- report ---------------------------------------------------------------------------------
s.tsafe_widths = [5 15 30 50];      % [m] SOURCE: user, corridor half-widths for T_safe
end
