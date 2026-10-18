function X = wpr_fx(X, G, em)
%WPR_FX Deterministic one-step model of the WP-R estimators, vectorized over columns.
%   X = WPR_FX(X, G, em), X (23 x M) states (WPR_INDEX), G (3 x M or 3 x 1) gyro
%   readings, em = WPR_MODEL. P2D_EKF_PREDICT with the gyro corrected by the
%   scale/cross-axis states (as DIAG2_AUG_PREDICT) and the drag scaled by kd:
%     r = wz_meas - bgz,  w_xy = w_xy_meas - c r - bg_xy,  wz = (1 - s) r
%     v' = g th + R f_d(R'(v - wbar - wg); D2 diag(kd))/m,  th' = R [-wy; wx]
%     p+ = p + dt v + dt^2/2 v',  v+ = v + dt v',  th+ = th + dt th',
%     psi+ = psi + dt wz,  gust and GNSS error: Gauss-Markov decay; others constant.
dt = em.dt;
if size(G, 2) == 1
    G = repmat(G, 1, size(X, 2));
end
r = G(3, :) - X(12, :);
wx = G(1, :) - X(20, :).*r - X(10, :);
wy = G(2, :) - X(21, :).*r - X(11, :);
wz = (1 - X(19, :)).*r;
c = cos(X(7, :));
s = sin(X(7, :));
a1 = X(3, :) - X(13, :) - X(15, :);
a2 = X(4, :) - X(14, :) - X(16, :);
vr1 = c.*a1 + s.*a2;
vr2 = -s.*a1 + c.*a2;
[f1, f2] = drag_cols(vr1, vr2, X(22, :), X(23, :), em.drag);
acc1 = em.g*X(5, :) + (c.*f1 - s.*f2)/em.m;
acc2 = em.g*X(6, :) + (s.*f1 + c.*f2)/em.m;
X(1, :) = X(1, :) + dt*X(3, :) + (0.5*dt^2)*acc1;
X(2, :) = X(2, :) + dt*X(4, :) + (0.5*dt^2)*acc2;
X(3, :) = X(3, :) + dt*acc1;
X(4, :) = X(4, :) + dt*acc2;
X(5, :) = X(5, :) + dt*(-c.*wy - s.*wx);
X(6, :) = X(6, :) + dt*(-s.*wy + c.*wx);
X(7, :) = X(7, :) + dt*wz;
X(15:16, :) = em.gust_a*X(15:16, :);
X(17:18, :) = em.beta_a*X(17:18, :);
end

function [f1, f2] = drag_cols(vr1, vr2, k1, k2, dm)
% P2D_DRAG for columns with D2 diag(kd): f = -(d0 + D1 vr + |vr| D2 (kd .* vr)).
sp = sqrt(vr1.^2 + vr2.^2);
u1 = k1.*vr1;
u2 = k2.*vr2;
f1 = -(dm.d0(1) + dm.D1(1, 1)*vr1 + dm.D1(1, 2)*vr2 + sp.*(dm.D2(1, 1)*u1 + dm.D2(1, 2)*u2));
f2 = -(dm.d0(2) + dm.D1(2, 1)*vr1 + dm.D1(2, 2)*vr2 + sp.*(dm.D2(2, 1)*u1 + dm.D2(2, 2)*u2));
end
