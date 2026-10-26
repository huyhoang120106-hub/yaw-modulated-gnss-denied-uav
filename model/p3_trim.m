function [x, w] = p3_trim(pl, g, wind, psi)
%P3_TRIM Hover trim of a P3_PARAMS platform: zero velocity, zero body rates.
%   [x, w] = P3_TRIM(pl, g) in still air: level, heading 0, rotor speeds from
%   sum(T) = m g and zero torque (4 linear equations in T_i = kT w_i^2).
%   [x, w] = P3_TRIM(pl, g, wind, psi): hovering in a constant wind (NED) with
%   heading psi; Newton iteration on roll, pitch and thrust so that
%   g e3 + R f = 0, then the rotor speeds of that thrust with zero torque.
%   x = [p; v; q; omega; Om] (17x1) with p = 0, Om = w.
if nargin < 3
    wind = zeros(3, 1);
    psi = 0;
end
A = [ones(1, 4); -pl.r(2, :); pl.r(1, :); pl.kQ/pl.kT*pl.s];
z = [0; 0; pl.m*g];                 % roll, pitch, total thrust
for it = 1:50
    r = resid(z, pl, g, wind, psi);
    if norm(r) < 1e-13
        break;
    end
    Jn = zeros(3);
    for j = 1:3
        dz = zeros(3, 1);
        dz(j) = 1e-7*max(1, abs(z(j)));
        Jn(:, j) = (resid(z + dz, pl, g, wind, psi) - resid(z - dz, pl, g, wind, psi))/(2*dz(j));
    end
    z = z - Jn\r;
end
Ti = A\[z(3); 0; 0; 0];
w = sqrt(Ti/pl.kT);
x = [zeros(6, 1); eul2q(z(1), z(2), psi); zeros(3, 1); w];
end

function r = resid(z, pl, g, wind, psi)
R = quat2rot_hamilton(eul2q(z(1), z(2), psi));
vr = R.'*(-wind);
fd = -(pl.d0 + pl.D1*vr + sqrt(vr.'*vr)*(pl.D2*vr));
r = [0; 0; g] + R*([0; 0; -z(3)] + fd)/pl.m;
end

function q = eul2q(phi, th, psi)
% ZYX Euler angles (yaw, pitch, roll) to a Hamilton quaternion [w x y z].
c = cos([phi th psi]/2);
s = sin([phi th psi]/2);
q = [c(1)*c(2)*c(3) + s(1)*s(2)*s(3);
     s(1)*c(2)*c(3) - c(1)*s(2)*s(3);
     c(1)*s(2)*c(3) + s(1)*c(2)*s(3);
     c(1)*c(2)*s(3) - s(1)*s(2)*c(3)];
end
