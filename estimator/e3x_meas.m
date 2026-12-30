function [h, H] = e3x_meas(x, em)
%E3X_MEAS Accelerometer x, y and heading predictions of e3x and their error-state Jacobian H (3 x 39) at
%   the nominal x (40). As E3_MEAS with the mixed drag law; the kd columns are always the full ones (the
%   'inflate' mode of E3X_STEP zeroes them there and moves their term into R).
ix = em.ix;
n = ix.n;
m = em.m;
r = x(ix.nrest);
q = x(ix.nq);
R = quat2rot_hamilton(q);
[fd, Ab, Fkd, vr] = e3x_drag(x(ix.nv), R, [r(7:8); x(ix.nwz)] + r(9:11), em.dm, r(19:21), em.jac_floor);
f2 = fd(1:2)/m;
Sa = r(22:25);
h = f2 + r(1:2) + [Sa(1)*f2(1) + Sa(2)*f2(2); Sa(3)*f2(1) + Sa(4)*f2(2)];
Ms = eye(2) + [Sa(1) Sa(2); Sa(3) Sa(4)];   % (I + S_a) on the drag specific force
Ga = Ms*Ab(1:2, :)*R.'/m;
H = zeros(3, n);
H(1:2, ix.v) = Ga;
H(1:2, ix.th) = Ga*skew(vr);
H(1:2, ix.wbar) = -Ga(:, 1:2);
H(1:2, ix.wz) = -Ga(:, 3);
H(1:2, ix.wg) = -Ga;
H(1:2, ix.kd) = Ms*Fkd(1:2, :)/m;
H(1:2, ix.ba(1:2)) = eye(2);
H(1:2, ix.Sa) = [f2(1) f2(2) 0 0; 0 0 f2(1) f2(2)];
u = R(:, 1);
dn = u(1)^2 + u(2)^2;
H(3, ix.th) = [-u(1)*u(3), -u(2)*u(3), dn]/dn;
h = [h; atan2(u(2), u(1))];
end

function S = skew(a)
S = [0, -a(3), a(2); a(3), 0, -a(1); -a(2), a(1), 0];
end
