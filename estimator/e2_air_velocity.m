function va = e2_air_velocity(f, drag, m, kd, va0, nw)
%E2_AIR_VELOCITY Estimator E2 v2 (PLAN_v5; analysis/staged/env/S3b_criteria.md): the body-frame horizontal air
%   velocity that the filter's own drag model gives for a measured horizontal specific force, WITHOUT the filter's
%   smoothing. Solves  f = -(d0 + D1k va + |va| D2k va) / m  for va (2x1) by Newton's method, with D1k = D1 diag(kd)
%   and D2k = D2 diag(kd) as in WPS_EKF_STEP_AUG (the same model the EKF uses; drag = drag.d0, drag.D1, drag.D2,
%   the 2x2 horizontal blocks; kd the drag scale states). f is the accelerometer block mean minus the filter's own
%   bias estimate. va0 ([] allowed) starts the iteration (e.g. the previous fix); default from the quadratic part.
%   nw: the solver's numerical settings (E1G_PARAMS): va_iter, va_rcond, va_tol, va_vmin, va_dqmin.
d0 = drag.d0(1:2);
D1k = drag.D1(1:2, 1:2)*diag(kd);
D2k = drag.D2(1:2, 1:2)*diag(kd);
r = -(m*f(:) + d0(:));              % D1k va + |va| D2k va = r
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
    nv = max(norm(va), nw.va_vmin);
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
