function [Z, H, Rd] = wpr_meas_cols(X, em)
%WPR_MEAS_COLS WPR_MEAS(.., 'accmag') for many points: Z (3 x M), H (3 x 23 x M), Rd (3 x M).
%   [Z, H, Rd] = WPR_MEAS_COLS(X, em). Rd holds the diagonal of Rm per point.
M = size(X, 2);
c = cos(X(7, :));
s = sin(X(7, :));
a1 = X(3, :) - X(13, :) - X(15, :);
a2 = X(4, :) - X(14, :) - X(16, :);
vr1 = c.*a1 + s.*a2;
vr2 = -s.*a1 + c.*a2;
dm = em.drag;
D2 = dm.D2;
sp = sqrt(vr1.^2 + vr2.^2);
k1 = X(22, :);
k2 = X(23, :);
E11 = D2(1, 1)*k1;  E12 = D2(1, 2)*k2;  E21 = D2(2, 1)*k1;  E22 = D2(2, 2)*k2;
g1 = E11.*vr1 + E12.*vr2;
g2 = E21.*vr1 + E22.*vr2;
f1 = -(dm.d0(1) + dm.D1(1, 1)*vr1 + dm.D1(1, 2)*vr2 + sp.*g1);
f2 = -(dm.d0(2) + dm.D1(2, 1)*vr1 + dm.D1(2, 2)*vr2 + sp.*g2);
on = sp > em.jac_floor;
spi = zeros(size(sp));
spi(on) = 1./sp(on);
A11 = -(dm.D1(1, 1) + on.*(E11.*sp + g1.*vr1.*spi));
A12 = -(dm.D1(1, 2) + on.*(E12.*sp + g1.*vr2.*spi));
A21 = -(dm.D1(2, 1) + on.*(E21.*sp + g2.*vr1.*spi));
A22 = -(dm.D1(2, 2) + on.*(E22.*sp + g2.*vr2.*spi));
m = em.m;
Z = [f1/m + X(8, :); f2/m + X(9, :); X(7, :)];
H = zeros(3, 23, M);
% G = A R'/m, R' = [c s; -s c]
G11 = (A11.*c - A12.*s)/m;  G12 = (A11.*s + A12.*c)/m;
G21 = (A21.*c - A22.*s)/m;  G22 = (A21.*s + A22.*c)/m;
H(1, 3, :) = G11;  H(1, 4, :) = G12;  H(2, 3, :) = G21;  H(2, 4, :) = G22;
H(1, 13, :) = -G11; H(1, 14, :) = -G12; H(2, 13, :) = -G21; H(2, 14, :) = -G22;
H(1, 15, :) = -G11; H(1, 16, :) = -G12; H(2, 15, :) = -G21; H(2, 16, :) = -G22;
H(1, 7, :) = -(A11.*(-vr2) + A12.*vr1)/m;
H(2, 7, :) = -(A21.*(-vr2) + A22.*vr1)/m;
H(1, 8, :) = 1;
H(2, 9, :) = 1;
H(1, 22, :) = -sp.*D2(1, 1).*vr1/m;  H(1, 23, :) = -sp.*D2(1, 2).*vr2/m;
H(2, 22, :) = -sp.*D2(2, 1).*vr1/m;  H(2, 23, :) = -sp.*D2(2, 2).*vr2/m;
H(3, 7, :) = 1;
Rd = repmat(diag(em.R_am), 1, M);
end
