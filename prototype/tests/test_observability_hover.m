function test_observability_hover()
%TEST_OBSERVABILITY_HOVER Hovering in wind at a fixed heading leaves exactly two
%   unobservable directions (accelerometer bias vs wind); yaw modulation removes them.
P = default_params();
P.traj.size = 0;
fixed = observability_information(P, struct('type', 'fixed', 'psi0', 0), 20);
modul = observability_information(P, struct('type', 'sinusoid', 'psi0', 0, ...
    'amp', 30*pi/180, 'period', 12), 20);
scale = max(fixed.eig);
assert(sum(fixed.eig < 1e-8*scale) == 2, ...
    sprintf('expected 2 unobservable directions, eig = %s', mat2str(fixed.eig(1:4)', 3)));
assert(modul.lambda_min > 1, sprintf('modulated lambda_min %.3g', modul.lambda_min));
assert(modul.sig_ba < 0.2*fixed.sig_ba, 'yaw modulation should shrink the bias uncertainty');
end
