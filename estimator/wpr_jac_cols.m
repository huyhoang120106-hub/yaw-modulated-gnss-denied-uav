function Phi = wpr_jac_cols(X, G, em)
%WPR_JAC_COLS WPR_JAC for many points at once: Phi (23 x 23 x M).
%   Phi = WPR_JAC_COLS(X, G, em), X (23 x M) states, G (3 x M) gyro readings.
%   Same entries as WPR_JAC (checked in TEST_WPR), assembled with vectorized
%   expressions so that the smoothers loop only over the matrix algebra.
dt = em.dt;
M = size(X, 2);
r = G(3, :) - X(12, :);
wx = G(1, :) - X(20, :).*r - X(10, :);
wy = G(2, :) - X(21, :).*r - X(11, :);
c = cos(X(7, :));
s = sin(X(7, :));
a1 = X(3, :) - X(13, :) - X(15, :);
a2 = X(4, :) - X(14, :) - X(16, :);
vr1 = c.*a1 + s.*a2;
vr2 = -s.*a1 + c.*a2;
[f1, f2, A11, A12, A21, A22, K11, K12, K21, K22] = drag_cols(vr1, vr2, X(22, :), X(23, :), em);
m = em.m;
F = zeros(23, 23, M);
F(1, 3, :) = 1;
F(2, 4, :) = 1;
F(3, 5, :) = em.g;
F(4, 6, :) = em.g;
% M = R A R'/m
B11 = c.*A11 - s.*A21;  B12 = c.*A12 - s.*A22;   % R A
B21 = s.*A11 + c.*A21;  B22 = s.*A12 + c.*A22;
M11 = (B11.*c - B12.*s)/m;  M12 = (B11.*s + B12.*c)/m;
M21 = (B21.*c - B22.*s)/m;  M22 = (B21.*s + B22.*c)/m;
F(3, 3, :) = M11;  F(3, 4, :) = M12;  F(4, 3, :) = M21;  F(4, 4, :) = M22;
F(3, 13, :) = -M11; F(3, 14, :) = -M12; F(4, 13, :) = -M21; F(4, 14, :) = -M22;
F(3, 15, :) = -M11; F(3, 16, :) = -M12; F(4, 15, :) = -M21; F(4, 16, :) = -M22;
% heading column: R([-fd2; fd1] - A [-vr2; vr1])/m
u1 = -f2 - (A11.*(-vr2) + A12.*vr1);
u2 = f1 - (A21.*(-vr2) + A22.*vr1);
F(3, 7, :) = (c.*u1 - s.*u2)/m;
F(4, 7, :) = (s.*u1 + c.*u2)/m;
% kd columns: R Dk/m
F(3, 22, :) = (c.*K11 - s.*K21)/m;  F(3, 23, :) = (c.*K12 - s.*K22)/m;
F(4, 22, :) = (s.*K11 + c.*K21)/m;  F(4, 23, :) = (s.*K12 + c.*K22)/m;
% tilt rows: RS = [R(:, 2), -R(:, 1)] = [-s, -c; c, -s]
F(5, 7, :) = -(c.*wx - s.*wy);
F(6, 7, :) = -(s.*wx + c.*wy);
F(5, 10, :) = s;   F(5, 11, :) = c;
F(6, 10, :) = -c;  F(6, 11, :) = s;
F(5, 12, :) = -s.*X(20, :) - c.*X(21, :);
F(6, 12, :) = c.*X(20, :) - s.*X(21, :);
F(5, 20, :) = s.*r;   F(5, 21, :) = c.*r;
F(6, 20, :) = -c.*r;  F(6, 21, :) = s.*r;
F(7, 12, :) = -(1 - X(19, :));
F(7, 19, :) = -r;
F(15, 15, :) = -1/em.gust_tau;
F(16, 16, :) = -1/em.gust_tau;
F(17, 17, :) = em.F0(17, 17);
F(18, 18, :) = em.F0(18, 18);
Phi = F*dt;
for i = 1:23
    Phi(i, i, :) = Phi(i, i, :) + 1;
end
end

function [f1, f2, A11, A12, A21, A22, K11, K12, K21, K22] = drag_cols(vr1, vr2, k1, k2, em)
% Drag f = -(d0 + D1 vr + |vr| D2k vr), D2k = D2 diag(kd), A = df/dvr, K = df/dkd.
dm = em.drag;
D2 = dm.D2;
sp = sqrt(vr1.^2 + vr2.^2);
E11 = D2(1, 1)*k1;  E12 = D2(1, 2)*k2;  E21 = D2(2, 1)*k1;  E22 = D2(2, 2)*k2;   % D2k
g1 = E11.*vr1 + E12.*vr2;
g2 = E21.*vr1 + E22.*vr2;
f1 = -(dm.d0(1) + dm.D1(1, 1)*vr1 + dm.D1(1, 2)*vr2 + sp.*g1);
f2 = -(dm.d0(2) + dm.D1(2, 1)*vr1 + dm.D1(2, 2)*vr2 + sp.*g2);
on = sp > em.jac_floor;
spi = zeros(size(sp));
spi(on) = 1./sp(on);
% d(|vr| D2k vr)/dvr = D2k |vr| + (D2k vr) vr'/|vr|; zero below the floor
A11 = -(dm.D1(1, 1) + on.*(E11.*sp + g1.*vr1.*spi));
A12 = -(dm.D1(1, 2) + on.*(E12.*sp + g1.*vr2.*spi));
A21 = -(dm.D1(2, 1) + on.*(E21.*sp + g2.*vr1.*spi));
A22 = -(dm.D1(2, 2) + on.*(E22.*sp + g2.*vr2.*spi));
K11 = -sp.*D2(1, 1).*vr1;  K12 = -sp.*D2(1, 2).*vr2;
K21 = -sp.*D2(2, 1).*vr1;  K22 = -sp.*D2(2, 2).*vr2;
end
