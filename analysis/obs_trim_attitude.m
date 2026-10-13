function [R, T, it, res] = obs_trim_attitude(mdl, w, psi, tol, maxit)
%OBS_TRIM_ATTITUDE Hover equilibrium attitude and thrust in a steady wind.
%   [R, T] = OBS_TRIM_ATTITUDE(mdl, w, psi, tol, maxit) solves v' = 0 at
%   ground velocity 0 with heading psi:  T R e3 = m g e3 + R f_d(R'(-w)).
%   The body z axis (thrust line, pointing down) is the direction of the
%   required force; x is the heading direction projected onto the plane
%   normal to it. Fixed-point iteration until the change in R is below tol.
%   it is the number of iterations, res = |v'| at the solution.
e3 = [0; 0; 1];
xc = [cos(psi); sin(psi); 0];
R = [cos(psi), -sin(psi), 0; sin(psi), cos(psi), 0; 0, 0, 1];
for it = 1:maxit
    F = mdl.m*mdl.g*e3 + R*obs_drag(R, -w, mdl);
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
F = mdl.m*mdl.g*e3 + R*obs_drag(R, -w, mdl);
T = norm(F);
res = norm(mdl.g*e3 - (T/mdl.m)*(R*e3) + R*obs_drag(R, -w, mdl)/mdl.m);
end
