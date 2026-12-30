% TEST_ENV_NN Stage ENV0b hybrid drag model: (1) ENV_NN_EVAL's Jacobian against central differences
% inside the training box, zero columns for clipped inputs; (2) with a zero-output network the
% NN step equals WPS_EKF_STEP_AUG.
root = add_project_paths();
rs = rand_stream(7);
net.mu = [3; -1];
net.sd = [2; 1.5];
net.ymu = [0.01; -0.02];
net.ysd = [0.05; 0.03];
net.W = {stream_randn(rs, 8, 2), stream_randn(rs, 8, 8), stream_randn(rs, 2, 8)};
net.b = {stream_randn(rs, 8, 1), stream_randn(rs, 8, 1), stream_randn(rs, 2, 1)};
nn = struct('net', net, 'box', [-10 10; -10 10]);
v = [2.3; -0.7];
[r, J] = env_nn_eval(nn, v);
h = 1e-6;
Jf = zeros(2);
for j = 1:2
    e = zeros(2, 1);
    e(j) = h;
    Jf(:, j) = (env_nn_eval(nn, v + e) - env_nn_eval(nn, v - e))/(2*h);
end
assert(max(abs(J(:) - Jf(:))) < 1e-7*max(1, max(abs(Jf(:)))), 'NN Jacobian');
nn.box = [-10 2; -10 10];
[r2, J2] = env_nn_eval(nn, v);
[r3, J3] = env_nn_eval(nn, [2 - 1e-9; v(2)]);
assert(all(J2(:, 1) == 0) && max(abs(J2(:, 2) - J3(:, 2))) < 1e-6, 'clipped column');
assert(max(abs(r2 - r3)) < 1e-6, 'clipped input');
% (2) zero network: equal to E0's step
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
z = net;
z.W{3} = 0*z.W{3};
z.b{3} = 0*z.b{3};
z.ymu = [0; 0];
o0 = o;
o0.nn = struct('net', z, 'box', [-20 20; -20 20]);
gy = [0.01; -0.02; 0.05];
ac = [-0.3; 0.1];
[x1, P1] = wps_ekf_step_aug(x, P, gy, ac, 0.3, [], em, o);
[x2, P2] = env_ekf_step_nn(x, P, gy, ac, 0.3, [], em, o0);
assert(max(abs(x1 - x2)) < 1e-14 && max(abs(P1(:) - P2(:))) < 1e-14, 'zero network = E0 step');
disp('test_env_nn PASS');
