% TEST_E2_AIR_VELOCITY Estimator E2 v2: the drag model inverted for the air velocity (quadratic, mixed and linear laws).
root = add_project_paths();
m = 7.91;
cases = {struct('d0', [0; 0; 0], 'D1', zeros(3), 'D2', diag([0.36 0.28 0.35])), ...
         struct('d0', [0; 0; 0], 'D1', diag([2.74 1.44 2.67]), 'D2', zeros(3)), ...
         struct('d0', [0.05; -0.02; 0], 'D1', diag([1.0 0.8 1.0]), 'D2', diag([0.2 0.15 0.2]))};
kd = [1.1; 0.9];
nw = struct('va_iter', 20, 'va_rcond', 1e-12, 'va_tol', 1e-9, 'va_vmin', 1e-6, 'va_dqmin', 1e-9);   % as E1G_PARAMS
for c = 1:numel(cases)
    dr = cases{c};
    for va_true = [[6; -2], [-3; 4], [0.5; 0.2], [-9; -7]]
        D1k = dr.D1(1:2, 1:2)*diag(kd);
        D2k = dr.D2(1:2, 1:2)*diag(kd);
        f = -(dr.d0(1:2) + D1k*va_true + norm(va_true)*(D2k*va_true))/m;
        va = e2_air_velocity(f, dr, m, kd, [], nw);
        assert(norm(va - va_true) < 1e-6, sprintf('law %d, va %s: got %s', c, mat2str(va_true'), mat2str(va', 4)));
        va2 = e2_air_velocity(f, dr, m, kd, va_true + [0.5; -0.5], nw);
        assert(norm(va2 - va_true) < 1e-6, 'warm start');
    end
end
disp('test_e2_air_velocity PASS');
