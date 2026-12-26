function va = e3_air_velocity(f2, dm, m, kd, vbz, va0, nw)
%E3_AIR_VELOCITY Stage S5, ticket T-Q (S5_design.md Section 7 Q): E2_AIR_VELOCITY in 3D. The body x, y air velocity va (2 x 1)
%   that e3x's own drag law gives for a measured horizontal specific force f2 (2 x 1: accelerometer block mean minus the
%   filter's bias estimate), with the body z airspeed vbz (the filter's own, a scalar) entering the norm:
%       f2 = -(d0 + D1k vb + |vb| D2k vb)(1:2) / m,   vb = [va; vbz],   |vb| = sqrt(va' va + vbz^2),
%   D1k = D1 diag(kd), D2k = D2 diag(kd) (E3X_DRAG; dm = em.dm, the 2 x 2 horizontal blocks are used, so D1 and D2 must be
%   diagonal as the truth's). Newton's method on va; Jacobian J = D1k + D2k (s I + va va' / s), s = |vb|. va0 ([] allowed)
%   starts the iteration. nw: the solver's numerical settings (E1G_PARAMS): va_iter, va_rcond, va_tol, va_vmin, va_dqmin.
%   With vbz = 0 it equals E2_AIR_VELOCITY (kd(1:2)). Sensor samples and the filter's own state only.
d0 = dm.d0(1:2);
D1k = dm.D1(1:2, 1:2)*diag(kd(1:2));
D2k = dm.D2(1:2, 1:2)*diag(kd(1:2));
r = -(m*f2(:) + d0(:));              % D1k va + s D2k va = r
if isempty(va0) || any(~isfinite(va0))
    dq = max(diag(D2k), nw.va_dqmin);
    dl = max(diag(D1k), 0);
    va = zeros(2, 1);
    for i = 1:2                     % per-axis start: dl v + dq |v| v = r (|v| ~ |v_i|)
        va(i) = sign(r(i))*(-dl(i) + sqrt(dl(i)^2 + 4*dq(i)*abs(r(i))))/(2*dq(i));
    end
else
    va = va0(:);
end
for it = 1:nw.va_iter
    nv = max(sqrt(va.'*va + vbz^2), nw.va_vmin);
    g = D1k*va + nv*(D2k*va) - r;
    J = D1k + D2k*(nv*eye(2) + (va*va.')/nv);
    if rcond(J) < nw.va_rcond
        break;
    end
    dv = J\g;
    va = va - dv;
    if norm(dv) < nw.va_tol
        break;
    end
end
end
