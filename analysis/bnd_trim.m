function [R, T, res] = bnd_trim(m, v, a, w, psi, tol, maxit)
%BND_TRIM Attitude and thrust that give the acceleration a at ground velocity v.
%   [R, T, res] = BND_TRIM(m, v, a, w, psi, tol, maxit), m from BND_MODEL_PARAMS,
%   wind w (NED), heading psi. Generalises OBS_TRIM_ATTITUDE (hover, a = 0):
%   T R e3 = m g e3 - m a + R f_d(R'(v - w)). The body z axis is the direction of
%   the required force; x is the heading direction projected onto the plane
%   normal to it. Fixed-point iteration until the change in R is below tol.
%   res = |v' - a| at the solution.
e3 = [0; 0; 1];
xc = [cos(psi); sin(psi); 0];
R = [cos(psi), -sin(psi), 0; sin(psi), cos(psi), 0; 0, 0, 1];
for it = 1:maxit
    F = m.m*m.g*e3 - m.m*a + R*obs_drag(R, v - w, m);
    T = norm(F);
    b3 = F/T;
    b2 = cross(b3, xc);
    b2 = b2/norm(b2);
    Rn = [cross(b2, b3), b2, b3];
    step = norm(Rn - R, 'fro');
    R = Rn;
    if step < tol
        break;
    end
end
F = m.m*m.g*e3 - m.m*a + R*obs_drag(R, v - w, m);
T = norm(F);
res = norm(m.g*e3 - (T/m.m)*(R*e3) + R*obs_drag(R, v - w, m)/m.m - a);
end
