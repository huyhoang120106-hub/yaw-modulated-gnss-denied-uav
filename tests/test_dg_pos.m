% TEST_DG_POS Diagnosis output of WPS_EKF_STEP_AUG (stage DX2 rev. 2, analysis/staged/env/DX_criteria.md): rows 13:18
% of the 4th output are the position after the prediction, after the accelerometer / magnetometer update and after the
% GNSS update; the final row block equals the returned position, rows 1:12 are unchanged by the addition, and with no
% GNSS fix the GNSS update moves nothing.
% Run: addpath('checks'); add_project_paths; runtests('tests/test_dg_pos.m')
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
[x1, ~, ~, dg] = wps_ekf_step_aug(x, P, gy, ac, 0.3, [], em, o);   % no fix (shared: MATLAB runs each section
                                    % with only this preamble)

%% (1) no GNSS fix
assert(numel(dg) == 18, 'dg must have 18 rows');
assert(max(abs(dg(17:18) - x1(1:2))) < 1e-12, 'dg(17:18) must be the returned position');
assert(max(abs(dg(17:18) - dg(15:16))) < 1e-12, 'no GNSS fix: the GNSS update must not move the position');
assert(max(abs(dg(9:12) - x1(13:16))) < 1e-12, 'dg(9:12) must stay the returned wind states');

%% (2) with a GNSS fix the GNSS update moves the position
[x2, ~, ~, dg2] = wps_ekf_step_aug(x, P, gy, ac, 0.3, x(1:2) + [3; -2], em, o);
assert(max(abs(dg2(17:18) - x2(1:2))) < 1e-12, 'dg(17:18) must be the returned position');
assert(norm(dg2(17:18) - dg2(15:16)) > 0, 'a GNSS fix must move the position');
assert(max(abs(dg2(13:14) - dg(13:14))) < 1e-12, 'the prediction does not depend on the fix');
fprintf('test_dg_pos: pass\n');
