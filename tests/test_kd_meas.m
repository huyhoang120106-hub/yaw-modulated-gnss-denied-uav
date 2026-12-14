% TEST_KD_MEAS Stage KM option of WPS_EKF_STEP_AUG (o.e1.kd_meas = 'inflate'; analysis/staged/env/KM_criteria.md):
% (1) with no drag-scale uncertainty (its P block and cross-covariances zero) the step equals the default (Schmidt)
% step exactly; (2) with drag-scale uncertainty, the measurement opens no cross-covariance channel: the step equals
% the 'nomeas' diagnosis step except for a larger accelerometer noise, so its velocity and wind covariances are not
% smaller than that step's, and the drag-scale columns of P stay as the prediction left them.
% Run: addpath('checks'); add_project_paths; runtests('tests/test_kd_meas.m')
root = add_project_paths();
addpath(fullfile(root, 'experiments', 'wpr'), fullfile(root, 'experiments', 'wpn'));
p = params_default();
w = wpr_params(p);
n = wpn_params(p);
c0 = sk8_px4_params(p);
oe = wpn_e0_std(struct('methods', {{'N2'}}, 'drag_u', NaN), c0, n);
em = wpr_model(p, w, zeros(2, 1), zeros(2, 1));
o = wps_ekf_consts_aug(em, struct('qc', 0, 'mag3', false), oe.e0_aug);
o.keep = ones(o.n, 1);
o.keep([22 23 o.ix_sa, o.ix_sg]) = 0;
x = zeros(o.n, 1);
x(3:4) = [5; 1];
x(5:6) = [0.02; -0.01];
x(7) = 0.3;
x(13:14) = [9; -4];
x(22:23) = 1;
P = 1e-2*eye(o.n);
P(22:23, 22:23) = 0;
gy = [0.01; -0.02; 0.05];
ac = [-2.1; 0.6];
oi = o; oi.e1 = struct('kd_meas', 'inflate');

%% (1) No drag-scale uncertainty: the option changes nothing
[x0, P0] = wps_ekf_step_aug(x, P, gy, ac, 0.3, [], em, o);
[x1, P1] = wps_ekf_step_aug(x, P, gy, ac, 0.3, [], em, oi);
assert(max(abs(x1 - x0)) < 1e-12 && max(max(abs(P1 - P0))) < 1e-12, 'inflate differs with no drag-scale uncertainty');

%% (2) With drag-scale uncertainty: no measurement channel, a larger noise than nomeas
P(22:23, 22:23) = 0.08^2*eye(2);
on = o; on.e1 = struct('dbg_kdpath', 'nomeas');
[xn, Pn] = wps_ekf_step_aug(x, P, gy, ac, 0.3, [], em, on);
[xi, Pi] = wps_ekf_step_aug(x, P, gy, ac, 0.3, [], em, oi);
[xs, Ps] = wps_ekf_step_aug(x, P, gy, ac, 0.3, [], em, o);
assert(all(diag(Pi([3 4 13 14], [3 4 13 14])) >= diag(Pn([3 4 13 14], [3 4 13 14])) - 1e-15), ...
    'inflate must not be more certain than nomeas (it adds noise)');
assert(max(abs(xi - xs)) > 0, 'inflate should differ from the Schmidt step when the scale is uncertain');
assert(max(max(abs(Pi(22:23, 22:23) - P(22:23, 22:23)))) < 1e-15, 'the drag-scale block must stay (consider)');
fprintf('test_kd_meas: pass\n');
