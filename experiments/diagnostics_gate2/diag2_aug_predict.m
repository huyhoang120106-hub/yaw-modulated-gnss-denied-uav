function [x, P, Phi] = diag2_aug_predict(x, P, gyro, em)
%DIAG2_AUG_PREDICT Time update of the D3 estimator: P2D_EKF_PREDICT plus gyro
%   scale factor and cross-axis states.
%   [x, P, Phi] = DIAG2_AUG_PREDICT(x, P, gyro, em), x = [x18; s; c] (21x1):
%   x18 the Phase 2 EKF state (P2D_EKF_INDEX), s the z gyro scale factor,
%   c = [S_xz; S_yz] the x, y gyro response to the yaw rate. With the yaw rate
%   r = wz - bgz, the gyro reading is corrected to first order before the
%   Phase 2 model is applied:
%     wz <- wz - s r,  [wx; wy] <- [wx; wy] - c r,
%   so psi' = (1 - s) r and theta' = R [0 -1; 1 0] (w_xy - b_xy - c r).
%   s and c are constants (no process noise).
n0 = numel(x) - 3;
s = x(n0 + 1);
c = x(n0 + (2:3));
r = gyro(3) - x(12);
gc = [gyro(1:2) - c*r; gyro(3) - s*r];
R = rot2d(x(7));
[xb, ~, Phi_b] = p2d_ekf_predict(x(1:n0), zeros(n0), gc, em);
dt = em.dt;
RS = [R(:, 2), -R(:, 1)];           % R*[0 -1; 1 0]
Phi = eye(n0 + 3);
Phi(1:n0, 1:n0) = Phi_b;
Phi(5:6, n0 + (2:3)) = -RS*(r*dt);
Phi(5:6, 12) = Phi(5:6, 12) + RS*c*dt;
Phi(7, n0 + 1) = -r*dt;
Phi(7, 12) = Phi(7, 12) + s*dt;
x = [xb; s; c];
Q = zeros(n0 + 3);
Q(1:n0, 1:n0) = em.Qd;
P = Phi*P*Phi.' + Q;
end
