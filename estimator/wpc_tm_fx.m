function X = wpc_tm_fx(X, g, tm)
%WPC_TM_FX One 5 ms step of the truth model (WPC_TM_INDEX), vectorized, complex-safe.
%   X = WPC_TM_FX(X, g, tm), X (40 x M), g (3 x 1) gyro reading, tm from
%   WPC_TM_MODEL. Body rates w = (I + S_g)^-1 (g - b_g0 - b_gm) (P2D_IMU inverted);
%   then the equations of P2D_TRUTH_STEP with one Euler step, as WPR_FX:
%     v' = g th + R f_d(R'(v - wbar - wg); D2 diag(kd))/m,  th' = R [-wy; wx],
%     psi' = wz (tilt step with the mid-step heading); gust, GNSS error and gyro Gauss-Markov bias decay; the rest constant.
dt = tm.dt;
M = size(X, 2);
y = repmat(g, 1, M) - X(24:26, :) - X(27:29, :);
S = X(30:38, :);
% A = I + S_g (column-major S), w = A \ y by the adjugate (complex-safe)
a11 = 1 + S(1, :); a21 = S(2, :); a31 = S(3, :);
a12 = S(4, :); a22 = 1 + S(5, :); a32 = S(6, :);
a13 = S(7, :); a23 = S(8, :); a33 = 1 + S(9, :);
c11 = a22.*a33 - a23.*a32; c12 = a13.*a32 - a12.*a33; c13 = a12.*a23 - a13.*a22;
c21 = a23.*a31 - a21.*a33; c22 = a11.*a33 - a13.*a31; c23 = a13.*a21 - a11.*a23;
c31 = a21.*a32 - a22.*a31; c32 = a12.*a31 - a11.*a32; c33 = a11.*a22 - a12.*a21;
det = a11.*c11 + a12.*c21 + a13.*c31;
wx = (c11.*y(1, :) + c12.*y(2, :) + c13.*y(3, :))./det;
wy = (c21.*y(1, :) + c22.*y(2, :) + c23.*y(3, :))./det;
wz = (c31.*y(1, :) + c32.*y(2, :) + c33.*y(3, :))./det;
c = cos(X(7, :));
s = sin(X(7, :));
a1 = X(3, :) - X(8, :) - X(10, :);
a2 = X(4, :) - X(9, :) - X(11, :);
vr1 = c.*a1 + s.*a2;
vr2 = -s.*a1 + c.*a2;
[f1, f2] = wpc_tm_drag(vr1, vr2, X(39, :), X(40, :), tm.drag);
acc1 = tm.g*X(5, :) + (c.*f1 - s.*f2)/tm.m;
acc2 = tm.g*X(6, :) + (s.*f1 + c.*f2)/tm.m;
X(1, :) = X(1, :) + dt*X(3, :) + (0.5*dt^2)*acc1;
X(2, :) = X(2, :) + dt*X(4, :) + (0.5*dt^2)*acc2;
X(3, :) = X(3, :) + dt*acc1;
X(4, :) = X(4, :) + dt*acc2;
cm = cos(X(7, :) + 0.5*dt*wz);       % heading at mid-step for the tilt (the truth turns within the step)
sm = sin(X(7, :) + 0.5*dt*wz);
X(5, :) = X(5, :) + dt*(-cm.*wy - sm.*wx);
X(6, :) = X(6, :) + dt*(-sm.*wy + cm.*wx);
X(7, :) = X(7, :) + dt*wz;
X(10:11, :) = tm.gust_a*X(10:11, :);
X(12:13, :) = tm.beta_a*X(12:13, :);
X(27:29, :) = tm.gm_a*X(27:29, :);
end
