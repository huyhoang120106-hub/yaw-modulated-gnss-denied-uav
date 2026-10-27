function [x, w, u] = p3_trim(pl, g, wind, psi)
%P3_TRIM Hover trim of a P3_PARAMS platform: zero velocity, zero body rates.
%   [x, w, u] = P3_TRIM(pl, g) in still air: level, heading 0, rotor thrusts T_i from
%   sum(T) = m g and zero torque (Newton on the 4 equations with the P3_ROTOR torque;
%   linear for Iris), then the rotor speeds w of those thrusts.
%   [x, w, u] = P3_TRIM(pl, g, wind, psi): hovering in a constant wind (NED) with
%   heading psi; Newton iteration on roll, pitch and thrust so that
%   g e3 + R f = 0, then the rotor thrusts of that total with zero torque.
%   x = [p; v; q; omega; Om] (17x1) with p = 0, Om = w. u: throttles of a table
%   platform (inverse of P3_THROTTLE), NaN for Iris.
if nargin < 3
    wind = zeros(3, 1);
    psi = 0;
end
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
% rotor thrusts: start from the hover torque / thrust ratio, Newton on the torque balance
[T0, Q0] = p3_rotor(speed(z(3)/4, pl), pl);
A = [ones(1, 4); -pl.r(2, :); pl.r(1, :); Q0/T0*pl.s];
b = [z(3); 0; 0; 0];
Ti = A\b;
for it = 1:50
    F = rotor_resid(Ti, pl) - b;
    if norm(F) < 1e-12*z(3)
        break;
    end
    Jn = zeros(4);
    for j = 1:4
        dT = zeros(4, 1);
        dT(j) = 1e-6*Ti(j);
        Jn(:, j) = (rotor_resid(Ti + dT, pl) - rotor_resid(Ti - dT, pl))/(2*dT(j));
    end
    Ti = Ti - Jn\F;
end
w = speed(Ti, pl);
if isempty(pl.tab)
    u = NaN(4, 1);
else
    u = interp1([0, pl.tab.w], [0, pl.tab.u], w);
end
x = [zeros(6, 1); eul2q(z(1), z(2), psi); zeros(3, 1); w];
end

function F = rotor_resid(Ti, pl)
% total thrust and the three body moments of rotor thrusts Ti
[~, Q] = p3_rotor(speed(Ti, pl), pl);
F = [sum(Ti); -pl.r(2, :)*Ti; pl.r(1, :)*Ti; pl.s*Q];
end

function w = speed(T, pl)
% rotor speed of thrust T (inverse of P3_ROTOR; Om^2 scaling outside the table)
if isempty(pl.tab)
    w = sqrt(T/pl.kT);
    return;
end
tb = pl.tab;
Tc = min(max(T, tb.T(1)), tb.T(end));
w = interp1(tb.T, tb.w, Tc).*sqrt(T./Tc);
w = w(:);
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
