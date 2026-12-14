% TEST_ENV_INS_STEP Baseline A0 (stage ENV): strapdown mechanization a = g theta + R (acc - b_a)
% reproduces constant-acceleration kinematics, and the covariance propagation uses the Jacobian of
% that mechanization (central differences, one column at a time; position rows to first order).
root = add_project_paths();
n = 33;
dt = 0.01;
em = struct('dt', dt, 'g', 9.81, 'gust_a', 1, 'beta_a', 1, 'R_gnss', eye(2));
Phi0 = eye(n);
Phi0(1:2, 3:4) = dt*eye(2);
Phi0(3:4, 5:6) = em.g*dt*eye(2);
Ham0 = zeros(3, n);
Ham0(3, 7) = 1;
Hg = zeros(2, n);
Hg(:, 1:2) = eye(2);
Hg(:, 17:18) = eye(2);
o = struct('Phi0', Phi0, 'ix_ea', 24:25, 'ea_a', 1, 'ix_sg', 30:33, 'Qd', zeros(n), 'q_ins', 0, ...
    'Ham0', Ham0, 'Ram', 1e30*eye(3), 'Hg', Hg);
% 1) tilt only, accelerometer = bias (no drag): a = g theta
x = zeros(n, 1);
x(5:6) = [0.01; -0.02];
x(8:9) = [0.02; -0.01];
x(19) = 0;
P = zeros(n);
N = 1000;
for k = 1:N
    [x, P] = env_ins_step(x, P, [0; 0; 0], [0.02; -0.01], 0, [], em, o);
end
T = N*dt;
a = em.g*[0.01; -0.02];
assert(max(abs(x(3:4) - a*T)) < 1e-9, 'velocity from tilt');
assert(max(abs(x(1:2) - 0.5*a*T^2)) < 1e-9, 'position from tilt');
% 2) heading 90 deg, body x specific force 0.1: north-east acceleration R acc = [0; 0.1]
x = zeros(n, 1);
x(7) = pi/2;
for k = 1:N
    [x, P] = env_ins_step(x, P, [0; 0; 0], [0.1; 0], pi/2, [], em, o);
end
assert(max(abs(x(3:4) - [0; 0.1]*T)) < 1e-9, 'velocity rotated by heading');
% 3) covariance: Phi columns against central differences of the step (no update, no noise)
x0 = zeros(n, 1);
x0(3:4) = [3; -1];
x0(5:6) = [0.03; 0.01];
x0(7) = 0.4;
x0(8:9) = [0.05; -0.02];
x0(10:12) = [1e-3; -2e-3; 5e-4];
gy = [0.02; -0.01; 0.1];
ac = [0.3; -0.2];
h = 1e-6;
for j = [3 5 6 7 8 9 10 11 12]
    e = zeros(n, 1);
    e(j) = h;
    xp = env_ins_step(x0 + e, zeros(n), gy, ac, 0.4, [], em, o);
    xm = env_ins_step(x0 - e, zeros(n), gy, ac, 0.4, [], em, o);
    fd = (xp - xm)/(2*h);
    P0 = zeros(n);
    P0(j, j) = 1;
    [~, P1] = env_ins_step(x0, P0, gy, ac, 0.4, [], em, o);
    d = sqrt(abs(diag(P1)));
    assert(max(abs(d(3:7) - abs(fd(3:7)))) < 1e-6, sprintf('Jacobian column %d', j));
    % position rows: first-order in dt as E0 (WPS_EKF_STEP_AUG); the 0.5 dt^2 a term is left out
    assert(max(abs(d(1:2) - abs(fd(1:2)))) < 0.5*em.g*dt^2 + 1e-6, sprintf('Jacobian column %d, p', j));
end
% 4) noise: velocity variance grows by q_ins per step
o.q_ins = 1e-6;
[~, P1] = env_ins_step(zeros(n, 1), zeros(n), [0; 0; 0], [0; 0], 0, [], em, o);
assert(abs(P1(3, 3) - 1e-6) < 1e-15 && abs(P1(4, 4) - 1e-6) < 1e-15, 'accelerometer noise');
disp('test_env_ins_step PASS');
