% TEST_PARAMS_DEFAULT Script-based matlab.unittest tests for config/params_default.
% Run: addpath('checks'); add_project_paths; runtests('tests/test_params_default.m')
% (GNU Octave: run('tests/test_params_default.m') after add_project_paths.)
% Each section is one test and uses only the variables defined above the first section.

p = params_default();

%% Chen & Bai SK8 values are used
assert(abs(p.uav.m - 7.910) < 1e-12);
assert(abs(p.uav.motor_to_motor - 1.0414) < 1e-12);
assert(isequal(diag(p.drag.D2).', [0.36 0.28 0.35]));
assert(isequal(diag(p.drag.D1_cb_linear_fit).', [2.74 1.44 2.67]));
assert(isequal(p.thrust.poly, [78.2270 1.0525 0.6386 0.8445 1.1095]));
assert(p.imu.rate == 200 && p.gnss.rate == 5 && p.mag.rate == 200);
assert(abs(p.wind.mean_speed - 7.0) < 1e-12);

%% Physical parameters are positive and consistent
assert(p.g > 9 && p.g < 10);
assert(all(eig(p.uav.J) > 0));
assert(all(diag(p.drag.D2) > 0) && all(diag(p.drag.D1) >= 0));
assert(p.sim.dt_truth < p.sim.dt_filter);
assert(abs(norm(p.mag.B_ned) - 1) < 1e-12);
assert(p.outage.t_loss >= 60);

%% Angles are stored in radians
assert(abs(p.yaw.amp - pi) < 1e-12);
assert(abs(p.yaw.rate - 30*pi/180) < 1e-12);
assert(abs(p.mag.heading_noise - 0.5*pi/180) < 1e-12);

%% Phase 1 analysis settings are complete
a = p.analysis;
assert(numel(a.cases) == 3);
assert(a.cases(1).yaw_rate == 0 && a.cases(2).yaw_rate == 0 && a.cases(3).yaw_rate ~= 0);
assert(any(strcmp(a.cases(1).sensors, 'gps')) && ~any(strcmp(a.cases(3).sensors, 'gps')));
assert(abs(norm(a.B_ned) - 1) < 1e-12);
