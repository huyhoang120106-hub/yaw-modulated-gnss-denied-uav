function fc = p3n_flyers(name, p, p3)
%P3N_FLYERS Named flyer configurations of stage S5 (S5_design.md Section 1; ticket T-M).
%   fc = P3N_FLYERS(name, p, p3): the configuration of one flyer, a struct with
%     kind   'e3x' | 'akf3' | 'e3p'   (which estimator family P3N_FLYER_STEP runs)
%     path   'nm' (the NM mission's figure-eight: designed half width, heading held, calibration on the last loop;
%            every NM-path competitor) | 'ours' (n3.mis.ours: wide figure-eight with heading changes, all loops)
%     em     struct of overrides handed to E3X_MODEL (d0, D1, kd_meas, q_wz, sig0_wz); empty: E0-3D settings
%   The run inputs the estimator may know (n3.e3x, the estimator draws, the nominal wind) are added by P3N_SETUP.
%   Only 'e3x0' exists in ticket T-M. TODO(T-A, T-e0p1, T-Q): configurations of the akf3 / e3p kinds and the
%   E2 flyers (kd_meas 'inflate', the post block) are added by their tickets, each with the class tags below.
%   p, p3 are the params of the run (unused by e3x0; later configurations derive values from them).
switch name
    case 'e3x0'
        fc.kind = 'e3x';            % [-] NUMERIC: E0-3D settings on the e3x core (every extension off)
        fc.path = 'nm';             % [-] NUMERIC: the NM mission's own figure-eight
        fc.em = struct();           % [-] NUMERIC: no override of E3X_MODEL, so e3x equals E0-3D (check E of T-E)
    otherwise
        error('p3n_flyers:name', 'unknown flyer configuration "%s" (only e3x0 is built; see the TODO in this file)', name);
end
fc.name = name;                     % [-] NUMERIC: label
end
