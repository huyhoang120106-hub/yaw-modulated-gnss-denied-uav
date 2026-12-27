function r = rf_params(acc_id, set)
%RF_PARAMS Settings of the replay of recorded real flights (analysis/staged/env/RF_criteria.md, stage A). One set for all vehicles and all filters.
%   r = RF_PARAMS(acc_id): acc_id = PX4 device id of the accelerometer in use, as logged; its type (bits 16-23, PX4 drv_sensor.h v1.15.4) selects the noise densities of that part.
%   set (default r.set0): which start setting of RF_criteria.md Section 10, 1-9; one for all vehicles and all filters.
%   An unknown type gets the noisiest values of the table. All numbers read again in the named datasheets on 2026-12-26 (typical values).
mg = 9.80665e-3;                    % [m/s^2] SOURCE: 1 mg, standard gravity
d2r = pi/180;                       % [rad/deg] SOURCE: definition
% type, gyro noise [deg/s/sqrt(Hz)], accelerometer noise [ug/sqrt(Hz)]
tab = [hex2dec('38') 0.004 100      % SOURCE: TDK ICM-20602 datasheet DS-000176, Tables 1-2, typical
    hex2dec('3C') 0.006 150         % SOURCE: TDK ICM-20689 datasheet DS-000114, Tables 1-2, typical
    hex2dec('41') 0.014 150         % SOURCE: Bosch BMI055 datasheet BST-BMI055-DS000, typical
    hex2dec('6A') 0.014 190         % SOURCE: Bosch BMI088 datasheet BST-BMI088-DS001, typical (accelerometer: the noisier axis, z)
    hex2dec('26') 0.0028 70         % SOURCE: TDK ICM-42688-P datasheet DS-000347, Tables 1-2, typical (accelerometer: z)
    hex2dec('34') 0.0038 110        % SOURCE: TDK ICM-45686 datasheet DS-000577, typical; accelerometer at the +-32 g range PX4 sets (ICM45686.cpp; 70 only up to +-8 g)
    hex2dec('25') 0.0175 285        % SOURCE: TDK ICM-20649 datasheet DS-000192, Tables 1-2, typical
    hex2dec('2E') 0.005 70          % SOURCE: TDK IIM-42653 datasheet DS-000529, Tables 1-2, typical (accelerometer: z)
    hex2dec('2B') 0.0038 70         % SOURCE: TDK IIM-42652 datasheet DS-000440, Tables 1-2, typical
    hex2dec('37') 0.007 160         % SOURCE: Bosch BMI270 datasheet BST-BMI270-DS000, typical, gyroscope in performance mode
    hex2dec('24') 0.01 300          % SOURCE: InvenSense MPU-9250 datasheet PS-MPU-9250A-01, Tables 1-2, typical, low-noise mode
    hex2dec('21') 0.005 400];       % SOURCE: InvenSense MPU-6000/6050 datasheet PS-MPU-6000A-00, typical
ty = mod(floor(acc_id/65536), 256); % [-] SOURCE: PX4 lib/drivers/device/Device.hpp, devtype byte
i = find(tab(:, 1) == ty, 1);     % [-] NUMERIC: row of the part
if isempty(i)
    r.gyro_nd = max(tab(:, 2))*d2r;         % [rad/s/sqrt(Hz)] SOURCE: computed, the noisiest part of the table
    r.acc_nd = max(tab(:, 3))*1e-3*mg;      % [m/s^2/sqrt(Hz)] SOURCE: computed, as above
else
    r.gyro_nd = tab(i, 2)*d2r;              % [rad/s/sqrt(Hz)] SOURCE: computed from the table
    r.acc_nd = tab(i, 3)*1e-3*mg;           % [m/s^2/sqrt(Hz)] SOURCE: computed from the table
end
r.known = ~isempty(i);              % [-] NUMERIC: the part is in the table
r.set0 = 3;                         % [-] NUMERIC: the start setting in force, chosen by stage A1 on 40 dev vehicles (run 52032939847, RF_stageA.md): heading 0.3 rad, the rest as at S8
if nargin < 2 || isempty(set)
    set = r.set0;                   % [-] NUMERIC: the default
end
head = [1*d2r, 3*d2r, 0.3];         % [rad] RANGE: std of one compass heading: 1 deg as at S8 (SK8_PX4_PARAMS), 3 deg, 0.3 rad (PX4 EKF2_HEAD_NOISE default, module.yaml v1.15.4)
start = [NaN NaN; 0.2 0.1; 0.05 0.02];      % [m/s^2, rad] RANGE: std of the accelerometer bias and of roll and pitch at the start: NaN = as at S8 (an uncalibrated sensor, datasheet tolerance); PX4 defaults EKF2_ABIAS_INIT, EKF2_ANGERR_INIT; a calibrated sensor
[i, j] = ind2sub([3 3], set);       % [-] NUMERIC: set = heading (1-3) + 3 (start - 1)
r.set = set;                        % [-] NUMERIC: the setting used
r.head_sig = head(i);               % [rad] RANGE: as above; used once per magnetometer sample (RF_STEP)
r.sig_ba = start(j, 1);             % [m/s^2] RANGE: as above
r.sig_tilt = start(j, 2);           % [rad] RANGE: as above
r.baro_sig = 3.5;                   % [m] SOURCE: PX4 EKF2_BARO_NOISE default, module.yaml v1.15.4; S8's 0.1 m is the sensor's resolution, not the pressure error of a flying drone (RF_criteria.md Section 11)
r.gnss_sig = 0.5;                   % [m] SOURCE: PX4 EKF2_GPS_P_NOISE default, module.yaml v1.15.4; one GNSS position noise for every filter (RF_criteria.md Section 13)
r.gnss_slow = 1e-3;                 % [m] NUMERIC: takes the slow GNSS position error of the simulation out: the logged GNSS position IS the reference here (RF_criteria.md Section 13)
r.law = p3n_wlaw('pool');           % [-] SOURCE: P3N_WLAW, the constant law of the S7 calibration flights: holds the wind together in the drag fit, the same for all filters
r.law_dev = struct('sig', 0.9120, 'T', 9.9592, 'q', 0.06727);    % [-] SOURCE: computed, experiments/rp/rf_settings.py --law on stage A2 (run 52040990608: 117 dev vehicles, 321 outages): the constant law of flyer e0cm5_dev (RF_criteria.md Section 4)
r.T_fit = 600;                      % [s] NUMERIC: the drag fit uses at most the last 600 s before the cut
r.t_settle = 30;                    % [s] NUMERIC: the alignment pass settles before its attitude is used
r.no_weight = 1e8;                  % [(m/s^2)^2] NUMERIC: accelerometer variance that takes the drag measurement out (alignment pass)
r.t_err = [20 40 60];               % [s] CHECK: RF_criteria.md Section 6
r.W = [20 50];                      % [m] CHECK: corridor widths, +-10 m and +-25 m
r.cgrid = 0.1:0.1:10;               % [-] NUMERIC: safety scales whose stop time is written for every outage (RF_criteria.md Section 14)
r.t_ref = 2;                        % [s] NUMERIC: an error time without a logged GNSS position takes the next one, at most this much later (RF_criteria.md Section 14)
r.chi2 = 5.991;                     % [-] SOURCE: chi-square, 2 dof, 95 %
r.scale = struct('e2cm5', [1.2 1.3], 'e0cm5_pool', [1.2 1.4], 'e0cm5_dev', [1.2 1.4], 'iaer1005', [1.4 1.5], 'iaer1005_q10', [1.4 1.4], ...  % [-] SOURCE: S7_calib_v5d.json, CRC_calib.json (frozen on S7); e0cm5_dev takes e0cm5_pool's
    'vb5', [1.4 1.5], 'vb5_q05', [1.4 1.3], 'e0p_def', [0.8 0.8], 'e0p_def_hd', [0.7 0.8], 'crc5x_pool', [1.2 1.4]);
r.flyers = {'e2cm5', 'iaer1005', 'iaer1005_q10', 'vb5', 'vb5_q05', 'e0p_def', 'e0p_def_hd', 'crc5x_pool', 'e0cm5_pool', 'e0cm5_dev'};     % [-] NUMERIC: RF_criteria.md Section 4
end
