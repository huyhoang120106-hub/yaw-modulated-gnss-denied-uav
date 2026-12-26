function r = rf_params(acc_id)
%RF_PARAMS Settings of the replay of recorded real flights (analysis/staged/env/RF_criteria.md, stage A). One set for all vehicles and all filters.
%   r = RF_PARAMS(acc_id): acc_id = PX4 device id of the accelerometer in use, as logged; its type (bits 16-23, PX4 drv_sensor.h v1.15.4) selects the noise densities of that part.
%   An unknown type gets the noisiest values of the table. The table's numbers were written down from memory of the named datasheets and are NOT YET CHECKED against them:
%   check before stage A of RF_criteria.md runs.
mg = 9.80665e-3;                    % [m/s^2] SOURCE: 1 mg, standard gravity
d2r = pi/180;                       % [rad/deg] SOURCE: definition
% type, gyro noise [deg/s/sqrt(Hz)], accelerometer noise [ug/sqrt(Hz)]
tab = [hex2dec('38') 0.004 100      % SOURCE: TDK ICM-20602 datasheet DS-000176, Tables 1-2, typical
    hex2dec('3C') 0.006 150         % SOURCE: TDK ICM-20689 datasheet DS-000114, Tables 1-2, typical
    hex2dec('41') 0.014 150         % SOURCE: Bosch BMI055 datasheet BST-BMI055-DS000, typical
    hex2dec('6A') 0.014 190         % SOURCE: Bosch BMI088 datasheet BST-BMI088-DS001, typical (accelerometer: the noisier axis, z)
    hex2dec('26') 0.0028 70         % SOURCE: TDK ICM-42688-P datasheet DS-000347, Tables 1-2, typical (accelerometer: z)
    hex2dec('34') 0.0038 70         % SOURCE: TDK ICM-45686 datasheet DS-000577, typical, low-noise mode
    hex2dec('25') 0.0175 285];      % SOURCE: TDK ICM-20649 datasheet DS-000192, Tables 1-2, typical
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
r.head_sig = 1*d2r;                 % [rad] RANGE: std of one compass heading, as at S8 (SK8_PX4_PARAMS c.mag.heading_noise, 1 deg); the replay spreads it over the 200 Hz steps between two magnetometer samples
r.law = p3n_wlaw('pool');           % [-] SOURCE: P3N_WLAW, the constant law of the S7 calibration flights: holds the wind together in the drag fit, the same for all filters
r.law_dev = [];                     % [-] STATE: the constant law of flyer e0cm5_dev, fitted on the dev vehicles (RF_criteria.md Section 4); empty until then
r.T_fit = 600;                      % [s] NUMERIC: the drag fit uses at most the last 600 s before the cut
r.t_settle = 30;                    % [s] NUMERIC: the alignment pass settles before its attitude is used
r.no_weight = 1e8;                  % [(m/s^2)^2] NUMERIC: accelerometer variance that takes the drag measurement out (alignment pass)
r.t_err = [20 40 60];               % [s] CHECK: RF_criteria.md Section 6
r.W = [20 50];                      % [m] CHECK: corridor widths, +-10 m and +-25 m
r.chi2 = 5.991;                     % [-] SOURCE: chi-square, 2 dof, 95 %
r.scale = struct('e2cm5', [1.2 1.3], 'e0cm5_pool', [1.2 1.4], 'e0cm5_dev', [1.2 1.4], 'iaer1005', [1.4 1.5], 'iaer1005_q10', [1.4 1.4], ...  % [-] SOURCE: S7_calib_v5d.json, CRC_calib.json (frozen on S7); e0cm5_dev takes e0cm5_pool's
    'vb5', [1.4 1.5], 'vb5_q05', [1.4 1.3], 'e0p_def', [0.8 0.8], 'e0p_def_hd', [0.7 0.8], 'crc5x_pool', [1.2 1.4]);
r.flyers = {'e2cm5', 'iaer1005', 'iaer1005_q10', 'vb5', 'vb5_q05', 'e0p_def', 'e0p_def_hd', 'crc5x_pool', 'e0cm5_pool', 'e0cm5_dev'};     % [-] NUMERIC: RF_criteria.md Section 4
end
