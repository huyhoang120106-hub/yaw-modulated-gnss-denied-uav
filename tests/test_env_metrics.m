% TEST_ENV_METRICS Stage ENV metrics: D_eps by interpolation, censoring, curves, frozen members.
root = add_project_paths();
addpath(fullfile(root, 'experiments', 'p2'));
e.t = 1:5;
e.d = 5*(1:5);
e.e = [1 2 3 4 5; 2 6 1200 NaN NaN; 0.1 0.2 0.3 0.4 0.5];
m = env_metrics(e, [3 5], [0 7.5 12.5 30], 1000);
assert(abs(m.D(1, 1) - 15) < 1e-12 && ~m.cens(1, 1) && m.D(1, 2) == 25 && m.cens(1, 2), 'row 1 (5 not exceeded: censored)');
assert(abs(m.D(2, 1) - (5 + 1/4*5)) < 1e-12 && abs(m.D(2, 2) - (5 + 3/4*5)) < 1e-12, 'row 2');
assert(all(m.cens(3, :)) && all(m.D(3, :) == 25), 'censored row');
assert(abs(m.curve(1, 2) - 1.5) < 1e-12 && isnan(m.curve(1, 4)) && isinf(m.curve(2, 4)), 'curves');
assert(abs(m.curve(2, 3) - (6 + 0.5*1194)) < 1e-9, 'curve interpolation');
disp('test_env_metrics PASS');
