function [x, P, Phi] = p2d_ekf_predict(x, P, gyro, em)
%P2D_EKF_PREDICT Phase 2 EKF time update over one IMU step with the gyro reading.
%   [x, P, Phi] = P2D_EKF_PREDICT(x, P, gyro, em). Model (estimator drag em.drag):
%     p' = v,  v' = g th + R f_d(R'(v - wbar - wg))/m
%     th' = R [-(wy - bgy); wx - bgx],  psi' = wz - bgz
%     b' = 0, wbar' = 0 (random walks), wg, beta: Gauss-Markov.
%   Phi = I + F dt is the transition matrix of the error (kept for Phase 6).
dt = em.dt;
v = x(3:4);
th = x(5:6);
R = rot2d(x(7));
wx = gyro(1) - x(10);
wy = gyro(2) - x(11);
vr = R.'*(v - x(13:14) - x(15:16));
[fd, A] = p2d_drag(vr, em.drag);
acc = em.g*th + R*fd/em.m;

F = em.F0;
M = R*A*R.'/em.m;
F(3:4, 3:4) = M;
F(3:4, 7) = R*([-fd(2); fd(1)] - A*[-vr(2); vr(1)])/em.m;
F(3:4, 13:14) = -M;
F(3:4, 15:16) = -M;
F(5:6, 7) = -R*[wx; wy];
F(5:6, 10:11) = [-R(:, 2), R(:, 1)];
Phi = eye(numel(x)) + F*dt;

x(1:2) = x(1:2) + dt*v + (0.5*dt^2)*acc;
x(3:4) = v + dt*acc;
x(5:6) = th + dt*(R*[-wy; wx]);
x(7) = x(7) + dt*(gyro(3) - x(12));
x(15:16) = em.gust_a*x(15:16);
x(17:18) = em.beta_a*x(17:18);
P = Phi*P*Phi.' + em.Qd;
end
