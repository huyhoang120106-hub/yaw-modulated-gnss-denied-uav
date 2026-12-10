% TEST_WIND_MIL Script-based matlab.unittest tests for the MIL-F-8785C low-altitude formulas.
% Run: addpath('checks'); add_project_paths; runtests('tests/test_wind_mil.m')
% (GNU Octave: run('tests/test_wind_mil.m') after add_project_paths.)
% Erratum 2026-10-29: the formulas take h in feet; three callers had passed metres.
% Each section is one test and uses only the variables defined above the first section.

root = add_project_paths();
for d = {'wpr', 'wps', 'wpn'}
    addpath(fullfile(root, 'experiments', d{1}));
end
p = params_default();
[L20, r20] = mil_low_altitude(20, p.wind.mil);

%% Scale length at 20 m is 116.1 m and sigma_w/sigma_u 0.556 (h in ft)
assert(abs(L20 - 116.1) < 0.05 && abs(r20 - 0.556) < 5e-4);
assert(abs(L20 - p.wind.L_u) < 1e-12);
h_ft = 20/0.3048;
assert(abs(L20 - 0.3048*h_ft/(0.177 + 0.000823*h_ft)^1.2) < 1e-9);

%% P3D wind case and WP1 bound settings use the same values
p3 = p3_params(p);
assert(p3.wind.altitude == 20 && abs(p3.wind.L_u - L20) < 1e-12 && abs(p3.wind.sigma_w/p3.wind.sigma_u - r20) < 1e-12);
b = bnd_params(p);
assert(abs(b.gust_sigma(3)/p.wind.sigma_u - r20) < 1e-12);

%% WP-N simulator: Dryden scale length of the test wind at 20 m
n = wpn_params(p);
w = wpr_params(p);
n.t_loss_range = [12 12];
n.outage = 2;
n.log_tau = 0:2;
r = wpn_simulate(p, w, n, 92101, 'test', struct('methods', {{'N2'}}));
assert(n.test_alt == 20 && abs(r.params.L - L20) < 1e-12);
