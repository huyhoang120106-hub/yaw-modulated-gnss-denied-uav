function k = p3n_condition(name, p)
%P3N_CONDITION Truth-side changes of one sensitivity condition of the 3D flights (analysis/staged/env/S78_criteria.md Sections 17 and 20 item 8).
%   k = P3N_CONDITION(name, p): k.imu = the IMU error block of the TRUE sensors, k.mass = factor on the TRUE mass, k.drag_case = the TRUE drag law ('' = the nominal
%   one of P3N_PARAMS). No flyer and no controller is told: they keep p and the
%   nominal platform. P3N_SETUP applies it only when cfg.cond is set; without it a flight is unchanged.
%     'imu'   every error the datasheet gives a maximum for is at its maximum (gyro and accelerometer noise density, gyro scale factor)
%     'mass'  a payload the drone was not told about
%     'drag'  the true drag is linear in the airspeed (Chen & Bai's linear fit), not the mixed law drawn per seed
k.name = name;                                  % [-] NUMERIC: label
k.imu = p.imu;                                  % [-] NUMERIC: no change, the nominal sensors
k.mass = 1;                                     % [-] NUMERIC: no change
k.drag_case = '';                               % [-] NUMERIC: no change, n3.truth_drag.case
switch name
    case 'imu'
        k.imu.gyro.noise_density = p.imu.gyro.noise_density_max;    % [rad/s/sqrt(Hz)] SOURCE: ICM-20689 datasheet Table 1, max
        k.imu.gyro.scale_bound = p.imu.gyro.scale_bound_max;        % [-] SOURCE: ICM-20689 datasheet Table 1, min / max +/-3 %
        k.imu.acc.noise_density = p.imu.acc.noise_density_max;      % [m/s^2/sqrt(Hz)] SOURCE: ICM-20689 datasheet Table 2, max
    case 'mass'
        k.mass = 1.2;                           % [-] RANGE: +20 % of the nominal mass (1.6 kg on 7.91 kg); a reported sensitivity value, not a claim about a payload
    case 'drag'
        k.drag_case = 'L';                      % [-] SOURCE: CB Sec. IV-B linear fit (P3N_TRUTH_DRAG case 'L'; user decisions 2026-10-13, 2026-12-04)
    otherwise
        error('p3n_condition:name', 'unknown condition "%s" (imu | mass | drag)', name);
end
end
