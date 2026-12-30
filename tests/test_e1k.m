% TEST_E1K Script-based tests for E1K_EKF_STEP and the block fusion of E1G_PRE (stage V3, estimator E1k):
% with a ready block whose mean is the sample and whose R is E0's, the step equals E0's exactly; between block
% ends only the heading row is fused (equal to E0's step with an infinite accelerometer noise); E1G_PRE in
% 'blkf' mode returns the block mean at each block end and a block-mean variance near sigma^2 / n_blk for
% white noise.
% Run: addpath('checks'); add_project_paths; runtests('tests/test_e1k.m')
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
zg = [0.5; -0.3];

%% A ready block with the sample as its mean and E0's R equals E0's step exactly
[x1, P1] = wps_ekf_step_aug(x, P, gy, ac, 0.3, zg, em, o);
[x2, P2] = e1k_ekf_step(x, P, gy, ac, 0.3, zg, em, o, struct('ready', true, 'z', ac, 'R', o.Ram(1:2, 1:2)));
assert(max(abs(x1 - x2)) == 0 && max(abs(P1(:) - P2(:))) == 0, 'ready block = E0');

%% Between block ends only the heading is fused (E0 with an infinite accelerometer noise)
oi = o;
oi.Ram(1:2, 1:2) = 1e12*eye(2);
[x1, P1] = wps_ekf_step_aug(x, P, gy, ac, 0.3, [], em, oi);
[x2, P2] = e1k_ekf_step(x, P, gy, [9; 9], 0.3, [], em, o, struct('ready', false, 'z', [NaN; NaN], 'R', []));
assert(max(abs(x1 - x2)) < 1e-8 && max(abs(P1(:) - P2(:))) < 1e-8, 'heading only');

%% E1G_PRE 'blkf': block mean at each block end; block-mean variance near sigma^2 / n_blk for white noise
g = struct('noise_est', 'blkf', 'n_blk', 40, 'a_blk', exp(-40*0.005/5), 's_nom2', 0, 'noise_adapt', true);
E = struct('g', g, 'oc', struct('Ram', diag([0.01 0.01 0.01])), 'dn', [0; 0], 'ap', [NaN; NaN], ...
    'bs', [0; 0], 'bn', 0, 'bm', NaN(2, 2), 'dnb', [0; 0]);
rs = rand_stream(92108);
z = stream_randn(rs, 2, 40000);
nr = 0;
Db = zeros(2, 0);
for k = 1:40000
    a = [0.2; -0.1] + 0.85*z(:, k);
    [E, ~, b] = e1g_pre(E, a);
    if b.ready
        nr = nr + 1;
        if k > 8000
            Db(:, end + 1) = E.dnb; %#ok<SAGROW>
        end
        if k == 40
            assert(max(abs(b.z - mean([0.2; -0.1] + 0.85*z(:, 1:40), 2))) < 1e-12, 'block mean');
        end
    end
end
assert(nr == 1000, 'one block per 40 samples');
rb = mean(Db, 2)/(0.85^2/40);       % time average of the exponential average (a single value scatters ~30 %)
assert(all(abs(rb - 1) < 0.15), sprintf('block variance %s', mat2str(rb', 3)));
disp('test_e1k PASS');
