% TEST_PARAMS_DEFAULT Script-based matlab.unittest tests for config/params_default.
% Run: addpath('checks'); add_project_paths; runtests('tests/test_params_default.m')
% (GNU Octave: run('tests/test_params_default.m') after add_project_paths.)
% Each section is one test and uses only the variables defined above the first section.

p = params_default();

%% Chen & Bai SK8 values are used
assert(abs(p.uav.m - 7.910) < 1e-12);
assert(abs(p.uav.motor_to_motor - 1.0414) < 1e-12);
assert(isequal(p.drag.d0, zeros(3, 1)) && isequal(p.drag.D1, zeros(3)));
assert(isequal(diag(p.drag.D2).', [0.36 0.28 0.35]));
assert(isequal(diag(p.drag.linear_fit.D1).', [2.74 1.44 2.67]) && isequal(p.drag.linear_fit.D2, zeros(3)));
assert(isequal(p.thrust.poly, [78.2270 1.0525 0.6386 0.8445 1.1095]));
assert(p.imu.rate == 200 && p.gnss.rate == 5 && p.mag.rate == 200);
assert(abs(p.wind.mean_speed - 7.0) < 1e-12);

%% ICM-20689 datasheet v2.2 values (Tables 1-2), in SI units
d2r = pi/180;
gy = p.imu.gyro;
ac = p.imu.acc;
assert(abs(gy.noise_density - 0.006*d2r) < 1e-15 && abs(gy.noise_density - 1.05e-4) < 1e-6);
assert(abs(gy.noise_density_max - 0.01*d2r) < 1e-15);
assert(abs(ac.noise_density - 150e-6*p.g) < 1e-15 && abs(ac.noise_density - 1.47e-3) < 1e-5);
assert(abs(ac.noise_density_max - 210e-6*p.g) < 1e-15);
assert(abs(gy.bias_bound - 0.0873) < 1e-4 && abs(ac.bias_bound - 0.785) < 1e-3);
assert(abs(gy.temp_coef_bound - 8.7e-4) < 1e-5 && abs(ac.temp_coef_bound - 7.4e-3) < 1e-4);
assert(gy.scale_bound == 0.02 && gy.scale_bound_max == 0.03 && ac.scale_bound == 0.02);
assert(gy.cross_axis_bound == 0.02 && ac.cross_axis_bound == 0.02);
assert(p.imu.temp.dT == 2 && isequal(p.imu.temp.dT_sweep, 0:5));
assert(abs(min(p.imu.scale_sweep) - 0.001) < 1e-15 && abs(max(p.imu.scale_sweep) - 0.03) < 1e-15);
assert(gy.bias_rw == 0 && ac.bias_rw == 0 && numel(gy.bias_rw_sweep) > 1 && numel(ac.bias_rw_sweep) > 1);

%% No IMU value is left blank
f = fieldnames(p.imu.gyro);
for i = 1:numel(f)
    assert(~any(isnan(p.imu.gyro.(f{i})(:))), f{i});
end
f = fieldnames(p.imu.acc);
for i = 1:numel(f)
    assert(~any(isnan(p.imu.acc.(f{i})(:))), f{i});
end

%% Every value cites a source or is tagged ASSUMPTION / NO_SOURCE
[untagged, n_values] = param_source_tags();
assert(isempty(untagged), strjoin(untagged, '; '));
assert(n_values > 50);

%% The tag checker finds a value without a tag
file = [tempname() '.m'];
fid = fopen(file, 'w');
fprintf(fid, 'function p = f()\n');
fprintf(fid, 'p.a = 1;  %% [m] SOURCE: x\n');
fprintf(fid, 'p.b = 2;  %% [m] no tag\n');
fprintf(fid, 'p.c(2) = struct(''n'', ''it''''s'', ...  %% ASSUMPTION: y\n    ''v'', 3);\n');
fprintf(fid, 'p.d(1, 1) = 4;\n');
fprintf(fid, 'q = p;\n');
fprintf(fid, 'p.e = ''%%'';  %% NO_SOURCE\n');
fprintf(fid, 'end\nfunction g()\nz = 5;\nend\n');
fclose(fid);
[untagged, n_values] = param_source_tags(file);
delete(file);
assert(n_values == 5 && numel(untagged) == 2);
assert(~isempty(strfind(untagged{1}, 'p.b')) && ~isempty(strfind(untagged{2}, 'p.d')));

%% Physical parameters are positive and consistent
assert(p.g > 9 && p.g < 10);
assert(all(eig(p.uav.J) > 0));
assert(all(abs(diag(p.uav.J).' - [0.28 0.28 0.54]) < 5e-3));
assert(p.uav.J_rel_sensitivity == 0.30);
assert(all(diag(p.drag.D2) > 0) && all(diag(p.drag.D1) >= 0));
assert(p.drag.est_rel_error == 0.15);
assert(p.sim.dt_truth < p.sim.dt_filter);
assert(abs(norm(p.mag.B_ned) - 1) < 1e-12);
assert(p.outage.t_loss >= 60);
assert(p.mc.runs == 50 && p.mc.runs_report == 200);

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
assert(numel(a.drag) == 3 && isequal([a.drag.gate], [true false false]));
assert(isequal(a.drag(1).D2, p.drag.D2));
assert(abs(a.drag(2).D2(1, 1) - 0.32) < 1e-15 && a.drag(2).D2(2, 2) == a.drag(2).D2(1, 1));
assert(a.drag(2).D2(3, 3) == p.drag.D2(3, 3));
assert(isequal(a.drag(3).D1, p.drag.linear_fit.D1) && isequal(a.drag(3).D2, zeros(3)));
