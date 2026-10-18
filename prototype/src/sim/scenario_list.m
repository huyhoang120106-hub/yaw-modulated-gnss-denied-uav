function S = scenario_list()
%SCENARIO_LIST Yaw policies compared in the study.
d2r = pi/180;

S = {};
S{end+1} = struct('name', 'Fixed heading', ...
    'yaw', struct('type', 'fixed', 'psi0', 0));
S{end+1} = struct('name', 'Path-tangent heading', ...
    'yaw', struct('type', 'path'));
S{end+1} = struct('name', 'Sinusoidal yaw (45 deg, 12 s)', ...
    'yaw', struct('type', 'sinusoid', 'psi0', 0, 'amp', 45*d2r, 'period', 12));
S{end+1} = struct('name', 'Yaw spin (18 deg/s)', ...
    'yaw', struct('type', 'spin', 'psi0', 0, 'rate', 18*d2r));
end
