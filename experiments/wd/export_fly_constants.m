function export_fly_constants(outfile)
%EXPORT_FLY_CONSTANTS Write the rule-H constants as the MATLAB parameter files define them to a JSON file (S7_data_criteria.md D-1).
%   export_fly_constants(outfile) writes {g, m, D2, T_rotor, n_rotor, tilt_max, K_R, va_max} read from params_default (p.g,
%   p.uav.m, p.drag.D2), p3_params / p3_sk8px4 (rotor thrust at 100 % throttle) and p3_mission_params (tilt_max, K_R, va_max).
%   s7_build_check.py compares the file with wind_fly.constants(). Nothing is computed here: values are copied, then written.
%   Run from any folder (CI: matlab -batch "addpath('experiments/wd'); export_fly_constants('results/fly_constants.json')").
root = fileparts(fileparts(fileparts(mfilename('fullpath'))));
addpath(fullfile(root, 'checks'));
add_project_paths();
for d = {'wpr', 'wpn', 'p3d'}
    addpath(fullfile(root, 'experiments', d{1}));
end
p = params_default();
c = sk8_px4_params(p);
pw = wpn_sk8px4(p, wpr_params(p), c, 'WORST');
p3 = p3_sk8px4(p3_params(pw), c);
mp = p3_mission_params(pw, p3);
s.g = p.g;                              % [m/s^2]
s.m = p.uav.m;                          % [kg]
s.D2 = max(diag(p.drag.D2));            % [N s^2/m^2] largest of the CB diagonal
s.T_rotor = mp.c.T_max;                 % [N] one rotor at 100 % throttle
s.n_rotor = numel(mp.pl.s);             % [-] rotors (spin signs of the platform)
s.tilt_max = mp.c.tilt_max;             % [rad]
s.K_R = mp.c.K_R;                       % [1/s]
s.va_max = mp.va_max;                   % [m/s] older 14.7 rounding of V45
txt = jsonencode(s);
fid = fopen(outfile, 'w');
assert(fid > 0, 'export_fly_constants:open');
fprintf(fid, '%s\n', txt);
fclose(fid);
end
