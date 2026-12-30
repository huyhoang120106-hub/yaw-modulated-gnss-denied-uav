function [R0, T0, fb0] = a3_trim(D1, D2, m, g, va, psi)
%A3_TRIM Trim of straight level flight for the 3D linear model (stage B3b): attitude R0
%   (body FRD -> NED, heading psi) and thrust T0 such that g e3 + R0 (-T0 e3 + fd) / m = 0,
%   fd = -(D1 v_rb + D2 |v_rb| v_rb), v_rb = R0' va, va = ground velocity - wind (NED, 3x1).
%   Newton on roll, pitch, thrust (as P3_TRIM). fb0: body specific force at the trim.
z = [0; 0; m*g];
for it = 1:60
    r = res(z, D1, D2, m, g, va, psi);
    if norm(r) < 1e-12
        break;
    end
    J = zeros(3);
    for j = 1:3
        dz = zeros(3, 1);
        dz(j) = 1e-7*max(1, abs(z(j)));
        J(:, j) = (res(z + dz, D1, D2, m, g, va, psi) - res(z - dz, D1, D2, m, g, va, psi))/(2*dz(j));
    end
    z = z - J\r;
end
R0 = eul2rot(z(1), z(2), psi);
T0 = z(3);
vb = R0.'*va;
fb0 = ([0; 0; -T0] - (D1*vb + norm(vb)*(D2*vb)))/m;
end

function r = res(z, D1, D2, m, g, va, psi)
R = eul2rot(z(1), z(2), psi);
vb = R.'*va;
r = [0; 0; g] + R*([0; 0; -z(3)] - (D1*vb + norm(vb)*(D2*vb)))/m;
end

function R = eul2rot(ph, th, ps)
% ZYX Euler (yaw ps, pitch th, roll ph), body FRD -> NED
cf = cos(ph); sf = sin(ph); ct = cos(th); st = sin(th); cp = cos(ps); sp = sin(ps);
R = [ct*cp, sf*st*cp - cf*sp, cf*st*cp + sf*sp;
     ct*sp, sf*st*sp + cf*cp, cf*st*sp - sf*cp;
     -st, sf*ct, cf*ct];
end
