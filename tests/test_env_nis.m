% TEST_ENV_NIS Stage ENV1b: ENV_EKF_STEP_NIS equals WPS_EKF_STEP_AUG exactly (x, P), and its
% accelerometer NIS is finite, non-negative and larger for a larger accelerometer residual.
% Stage ENV1c: with the log-likelihood output, x and P are unchanged (with and without GNSS); the
% log-likelihood is finite and lower for a larger residual; a GNSS update adds its own term.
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
o.keep([o.ix_sa, o.ix_sg]) = 0;
x = zeros(o.n, 1);
x(3:4) = [4; 1];
x(5:6) = [0.02; -0.01];
x(7) = 0.3;
x(13:14) = [1; -0.5];
x(22:23) = 1;
P = 1e-2*eye(o.n);
gy = [0.01; -0.02; 0.05];
ac = [-0.3; 0.1];
[x1, P1] = wps_ekf_step_aug(x, P, gy, ac, 0.3, [], em, o);
[x2, P2, ~, na] = env_ekf_step_nis(x, P, gy, ac, 0.3, [], em, o);
assert(max(abs(x1 - x2)) == 0 && max(abs(P1(:) - P2(:))) == 0, 'same step as E0');
assert(isfinite(na) && na >= 0, 'NIS finite and non-negative');
% a larger accelerometer reading (larger residual against the same prediction) gives a larger NIS
[~, ~, ~, nb] = env_ekf_step_nis(x, P, gy, ac + 9*(ac - [0; 0]), 0.3, [], em, o);
assert(nb > na, 'NIS grows with the residual');
% stage ENV1c: log-likelihood output
[x3, P3, ~, ~, l3] = env_ekf_step_nis(x, P, gy, ac, 0.3, [], em, o);
assert(max(abs(x1 - x3)) == 0 && max(abs(P1(:) - P3(:))) == 0, 'same step with the ll output');
assert(isfinite(l3), 'll finite');
[~, ~, ~, ~, l4] = env_ekf_step_nis(x, P, gy, ac + 9*ac, 0.3, [], em, o);
assert(l4 < l3, 'll lower for a larger residual');
zg = [0.5; -0.3];
[x5, P5] = wps_ekf_step_aug(x, P, gy, ac, 0.3, zg, em, o);
[x6, P6, ~, ~, l6] = env_ekf_step_nis(x, P, gy, ac, 0.3, zg, em, o);
assert(max(abs(x5 - x6)) == 0 && max(abs(P5(:) - P6(:))) == 0, 'same step with GNSS');
assert(isfinite(l6) && l6 ~= l3, 'GNSS term added');
disp('test_env_nis PASS');
