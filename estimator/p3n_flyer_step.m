function F = p3n_flyer_step(F, sens)
%P3N_FLYER_STEP One 200 Hz step of a flyer (S5_design.md Section 1; ticket T-M).
%   F = P3N_FLYER_STEP(F, sens): sens as P3N_SENSORS (t, k, gyro (3), acc (3), head, zb ([] or 1), zg ([] or 3),
%   zv ([] or 3)). Dispatches on F.kind. For 'e3x' the step is E3X_STEP; the body rate of the corrected gyro is kept
%   for the controller (E3X_DYN, as P3_MISSION keeps om_e). Sensor samples only.
switch F.kind
    case 'e3x'
        [F.x, F.P, F.info] = e3x_step(F.x, F.P, sens.gyro, sens.acc, sens.head, sens.zb, sens.zg, F.em);
        [~, ~, F.om] = e3x_dyn(F.x, sens.gyro, sens.acc, F.em);
        % TODO(T-Q): the E2 post block (block means from sens.zv, calibration window, law update) runs here
    case 'akf3'
        error('p3n_flyer_step:kind', 'TODO(T-A): the akf3 kind is not built yet');
    case 'e3p'
        error('p3n_flyer_step:kind', 'TODO(T-e0p1): the e3p kind is not built yet');
    otherwise
        error('p3n_flyer_step:kind', 'unknown flyer kind "%s"', F.kind);
end
F.k = F.k + 1;
end
