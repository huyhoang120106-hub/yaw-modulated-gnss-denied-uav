function Z = wpr_hx(X, em)
%WPR_HX Accelerometer x, y and magnetometer heading of WPR_MEAS, vectorized over columns.
%   Z = WPR_HX(X, em), X (23 x M): Z (3 x M) = [f_d/m + ba; psi].
c = cos(X(7, :));
s = sin(X(7, :));
a1 = X(3, :) - X(13, :) - X(15, :);
a2 = X(4, :) - X(14, :) - X(16, :);
vr1 = c.*a1 + s.*a2;
vr2 = -s.*a1 + c.*a2;
sp = sqrt(vr1.^2 + vr2.^2);
dm = em.drag;
u1 = X(22, :).*vr1;
u2 = X(23, :).*vr2;
f1 = -(dm.d0(1) + dm.D1(1, 1)*vr1 + dm.D1(1, 2)*vr2 + sp.*(dm.D2(1, 1)*u1 + dm.D2(1, 2)*u2));
f2 = -(dm.d0(2) + dm.D1(2, 1)*vr1 + dm.D1(2, 2)*vr2 + sp.*(dm.D2(2, 1)*u1 + dm.D2(2, 2)*u2));
Z = [f1/em.m + X(8, :); f2/em.m + X(9, :); X(7, :)];
end
