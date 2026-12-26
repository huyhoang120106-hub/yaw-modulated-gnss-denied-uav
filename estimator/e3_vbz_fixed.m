function [va, vbz, wh, info] = e3_vbz_fixed(f2, U, R, dm, m, kd, g)
%E3_VBZ_FIXED E2 v3 (L28 fix, analysis/SO_LOI.md): the body z airspeed and the horizontal wind of one E2 sample from SENSORS ONLY.
%   The filter's own vertical wind state is unobservable (its correlation with the truth is about 0, diag2), so v2's vbz (the body z of
%   x(nv) minus the filter's wind) leaks that state into the observed horizontal wind, in proportion to the tilt. Here the vertical wind
%   is taken as 0 (as E3_DRAGFIT does) and vbz is the fixed point of
%       va  = E3_AIR_VELOCITY(f2, dm, m, kd, vbz, va, g)           the body x, y air velocity the drag law gives for f2
%       wh  = U(1:2) - R(1:2, :) [va; vbz]                          the horizontal wind
%       vbz = R(:, 3)' (U - [wh; 0])                                 the body z airspeed with that wind and no vertical wind
%   started at the zero-wind value vbz = R(:, 3)' U, at most g.v3_iter rounds, stopped early when |dvbz| < g.v3_tol.
%   [va, vbz, wh, info] = E3_VBZ_FIXED(f2, U, R, dm, m, kd, g): f2 (2 x 1) accelerometer block mean minus the bias estimate, U (3 x 1) the
%   GNSS velocity (NED), R (3 x 3) R_hat at the fix (body -> NED), dm / m / kd the drag model (em.dm, em.m, drag scale), g the settings
%   (E3_AIR_VELOCITY's va_* and g.v3_iter, g.v3_tol). The returned va is for the returned vbz and wh = U(1:2) - R(1:2, :) [va; vbz].
%   info: conv (|dvbz| < tol reached), nit, dvbz (the last change). va, vbz, wh are NaN when the Newton solve of E3_AIR_VELOCITY fails.
%   Inputs are sensor samples and the filter's attitude and drag scale only; no wind state and no truth is read.
vbz = R(:, 3).'*U(:);
va = [];
conv = false;
dv = Inf;
nit = 0;
for it = 1:g.v3_iter
    nit = it;
    va = e3_air_velocity(f2, dm, m, kd, vbz, va, g);
    if ~all(isfinite(va))
        break;
    end
    wh = U(1:2) - R(1:2, :)*[va; vbz];
    vn = R(:, 3).'*(U(:) - [wh; 0]);
    dv = abs(vn - vbz);
    vbz = vn;
    if dv < g.v3_tol
        conv = true;
        break;
    end
end
if all(isfinite(va)) && isfinite(vbz)
    va = e3_air_velocity(f2, dm, m, kd, vbz, va, g);        % the air velocity of the final vbz (one round after the last change)
end
if all(isfinite(va)) && isfinite(vbz)
    wh = U(1:2) - R(1:2, :)*[va; vbz];
else
    va = NaN(2, 1);
    vbz = NaN;
    wh = NaN(2, 1);
end
info = struct('conv', conv, 'nit', nit, 'dvbz', dv);
end
