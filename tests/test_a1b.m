% Script-based tests of the stage A1b bound (analysis/staged/A1b_criteria.md, T5).
root = fileparts(fileparts(mfilename('fullpath')));
addpath(fullfile(root, 'checks'));
add_project_paths();
for d = {'wpr', 'wpn'}
    addpath(fullfile(root, 'experiments', d{1}));
end
p = params_default();
w = wpr_params(p);
n = wpn_params(p);
c = sk8_px4_params(p);
p = wpn_sk8px4(p, w, c, 'WORST');
P = a1b_params(p, c, n, 5, [-4; 6], 1.0);
P.T_pre = 100;
P.T_post = 60;
%% T5a: the post-loss position variance grows with the gust sigma and the accelerometer noise
sg = [0.5 1 1.5];
an = [0.5 1 2];
r = zeros(1, 3);
for i = 1:3
    Q = P;
    Q.sigma = sg(i);
    D = wpn_dryden2(10, Q.dt, Q.sigma, Q.L);
    Q.P0(13:15, 13:15) = D.P0;
    B = a1b_bound(Q, [], 20, 1, 1);
    r(i) = trace(B.Ppp(:, :, end));
end
assert(all(diff(r) > 0), 'T5a gust: %s', mat2str(r, 4));
for i = 1:3
    Q = P;
    Q.acc_nd = P.acc_nd*an(i);
    B = a1b_bound(Q, [], 20, 1, 1);
    r(i) = trace(B.Ppp(:, :, end));
end
assert(all(diff(r) > 0), 'T5a acc noise: %s', mat2str(r, 4));
%% T5b: gust and IMU noises off, every state known at t_loss: no growth
Q = P;
Q.gust_off = 1;
Q.imu_off = 1;
Q.gm_sigma = 0;
B = a1b_bound(Q, 1:21, 20, 1, 1);
assert(trace(B.Ppp(:, :, end)) < 0.01, 'T5b: %g', trace(B.Ppp(:, :, end)));
disp('test_a1b: pass');
