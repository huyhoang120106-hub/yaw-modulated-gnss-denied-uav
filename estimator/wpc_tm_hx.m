function Z = wpc_tm_hx(X, dT, tm)
%WPC_TM_HX Accelerometer x, y and heading of the truth model, vectorized, complex-safe.
%   Z = WPC_TM_HX(X, dT, tm): rows x, y of (I + S_a) f_body + b_a0 + c_a dT
%   (P2D_IMU; f_body = [f_d/m; -g sqrt(1 + |th|^2)], P2D_TRUTH_STEP), and psi.
c = cos(X(7, :));
s = sin(X(7, :));
a1 = X(3, :) - X(8, :) - X(10, :);
a2 = X(4, :) - X(9, :) - X(11, :);
vr1 = c.*a1 + s.*a2;
vr2 = -s.*a1 + c.*a2;
[f1, f2] = wpc_tm_drag(vr1, vr2, X(39, :), X(40, :), tm.drag);
fx = f1/tm.m;
fy = f2/tm.m;
fz = -tm.g*sqrt(1 + X(5, :).^2 + X(6, :).^2);
Sa = X(18:23, :);
ax = fx + Sa(1, :).*fx + Sa(3, :).*fy + Sa(5, :).*fz + X(14, :) + X(16, :)*dT;
ay = fy + Sa(2, :).*fx + Sa(4, :).*fy + Sa(6, :).*fz + X(15, :) + X(17, :)*dT;
Z = [ax; ay; X(7, :)];
end
