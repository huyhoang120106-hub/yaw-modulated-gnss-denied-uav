function fc = p3n_flyers(name, p, p3)
%P3N_FLYERS Named flyer configurations of stage S5 (S5_design.md Section 1; ticket T-M).
%   fc = P3N_FLYERS(name, p, p3): the configuration of one flyer, a struct with
%     kind   'e3x' | 'akf3' | 'e3p'   (which estimator family P3N_FLYER_STEP runs)
%     path   'nm' (the NM mission's figure-eight: designed half width, heading held, calibration on the last loop;
%            every NM-path competitor) | 'ours' (n3.mis.ours: wide figure-eight with heading changes, all loops)
%     em     struct of overrides handed to E3X_MODEL (d0, D1, kd_meas, q_wz, sig0_wz); empty: E0-3D settings
%   The run inputs the estimator may know (n3.e3x, the estimator draws, the nominal wind) are added by P3N_SETUP.
%   'e3x0' (ticket T-M) and 'e2cm', 'e0cm' (ticket T-Q, horizontal law). TODO(T-A, T-e0p1): configurations of the akf3 / e3p kinds
%   are added by their tickets, each with the class tags below. fc.post (optional struct): overrides of the E2 post block's
%   settings (E1G_PARAMS) handed to E3G_POST_INIT; empty = no post block (e3x0).
%   p, p3 are the params of the run (unused by e3x0; later configurations derive values from them).
switch name
    case 'e3x0'
        fc.kind = 'e3x';            % [-] NUMERIC: E0-3D settings on the e3x core (every extension off)
        fc.path = 'nm';             % [-] NUMERIC: the NM mission's own figure-eight
        fc.em = struct();           % [-] NUMERIC: no override of E3X_MODEL, so e3x equals E0-3D (check E of T-E)
    case {'e2cm', 'e0cm'}
        % stage RN revision 3 / 4 (RN_criteria.md; wpn_simulate.m:2927-2943): OURS = E2 YC (the wind law identified in flight from
        % the observed wind, the drag calibrated on the whole series, its claimed uncertainty carried as accelerometer noise
        % 'inflate', the accelerometer noise estimated, E3G_PRE) on our wide figure-eight with all loops; e0cm = e2cm WITHOUT its
        % mechanism (the law identified and used by the calibration, but the filter's wind slots stay nominal)
        fc.kind = 'e3x';            % [-] NUMERIC: the e3x core
        fc.path = 'ours';           % [-] NUMERIC: n3.mis.ours, wide figure-eight with heading changes, all loops (s3_cells e2cm / e0cm)
        fc.em = struct('kd_meas', 'inflate');   % [-] NUMERIC: stage KM (wpn_simulate.m:2937)
        fc.post = struct('e2', true, 'e2_obs', true, 'cal', true, 'cal_pre', false, 'cal_method', 'sm', 'cal_wind', 'filter', ...   % [-] NUMERIC: E2 v2 observed wind, whole-series fit, NM window after the return (env_run.m:113-116)
            'e2_apply', strcmp(name, 'e2cm'));   % e0cm: e2_apply false (wpn_simulate.m:2940-2946)
    otherwise
        error('p3n_flyers:name', 'unknown flyer configuration "%s" (e3x0, e2cm, e0cm are built; see the TODO in this file)', name);
end
fc.name = name;                     % [-] NUMERIC: label
end
