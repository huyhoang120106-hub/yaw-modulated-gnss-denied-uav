% TEST_EKF_SD_PREDICT Stage B2 strapdown velocity prediction (estimator/ekf_sd_predict.m):
% (1) no bias, vibration or scale: the acceleration is g theta + R acc; (2) the velocity rows of Phi are the
% derivatives of v + dt ac with respect to the prior state (central differences, 29 states with vibration and scale
% states); (3) Qv acts on the velocity only, symmetric, R diag(qa) R' dt^2.
rs = rand_stream(11);
n = 29;
o = struct('ix_ea', 24:25, 'ix_sa', 26:29, 'sd_qa', [0.04; 0.09]);
dt = 0.005; g = 9.81;
x = 0.1*stream_randn(rs, n, 1); x(7) = 0.7; x(3:4) = [4; -1];
acc = [1.2; -0.8];
R = [cos(x(7)) -sin(x(7)); sin(x(7)) cos(x(7))];
Phi = eye(n); Phi(3, 5) = g*dt; Phi(4, 6) = g*dt; Phi(3:4, 13:16) = 0.3;   % junk the predictor must replace
% (1)
x0 = zeros(n, 1); x0(5:6) = [0.01; -0.02]; x0(7) = 0.7;
ac0 = ekf_sd_predict(x0, Phi, acc, R, dt, g, o);
assert(norm(ac0 - (g*x0(5:6) + R*acc)) < 1e-12, 'plain strapdown acceleration wrong');
% (2)
[~, Ph] = ekf_sd_predict(x, Phi, acc, R, dt, g, o);
f = @(z) z(3:4) + dt*ekf_sd_predict(z, Phi, acc, [cos(z(7)) -sin(z(7)); sin(z(7)) cos(z(7))], dt, g, o);
J = zeros(2, n); h = 1e-6;
for j = 1:n
    e = zeros(n, 1); e(j) = h;
    J(:, j) = (f(x + e) - f(x - e))/(2*h);
end
assert(max(max(abs(Ph(3:4, :) - J))) < 1e-8, 'velocity rows of Phi differ from the derivative');
% (3)
[~, ~, Qv] = ekf_sd_predict(x, Phi, acc, R, dt, g, o);
Qe = zeros(n); Qe(3:4, 3:4) = R*diag(o.sd_qa)*R.'*dt^2;
assert(norm(Qv - Qe) < 1e-15 && norm(Qv - Qv.') < 1e-15, 'Qv wrong');
fprintf('test_ekf_sd_predict: pass\n');
