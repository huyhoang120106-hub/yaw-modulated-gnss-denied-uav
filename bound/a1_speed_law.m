function [Ls, T] = a1_speed_law(v, W, wd, P)
%A1_SPEED_LAW Predicted safe distance L*(v) = v T(v) (stage A1, C2 prediction).
%   [Ls, T] = A1_SPEED_LAW(v, W, wd, P): v ground speeds along North [m/s], W corridor [m],
%   wd mean wind (2x1, N-E, blowing toward), P struct sigma (gust std), L (Dryden scale),
%   sigma_eps (drag-scale relative error std), sigma_b (effective accelerometer error std,
%   m/s^2), m [kg], D2 (quadratic drag, N s^2/m^2), va_max [m/s], t (time grid [s]), Z (2 x N
%   standard normals). Per-axis error covariance: the Dryden wind floor at the air speed
%   V = |v x - wd| (A1_FLOOR_DRYDEN, mean-wind frame) plus constant velocity errors in the air
%   frame: drag scale sigma_eps V / 2 (along the air velocity) and the effective
%   accelerometer error through the drag gradient, m sigma_b / (2 D2 V) along and
%   m sigma_b / (D2 V) across. T(v): first t with the median of the 2D error radius >= W/2.
%   Infeasible speeds (V > va_max): NaN.
Ls = NaN(size(v));
T = NaN(size(v));
rw = wd/max(norm(wd), eps);
Rw = [rw, [-rw(2); rw(1)]];
for i = 1:numel(v)
    va = v(i)*[1; 0] - wd;
    V = norm(va);
    if V > P.va_max
        continue;
    end
    ra = va/V;
    Ra = [ra, [-ra(2); ra(1)]];
    F = a1_floor_dryden(P.sigma, P.L, max(V, 0.5), P.t);
    sa = (P.sigma_eps*V/2)^2 + (P.m*P.sigma_b/(2*P.D2*V))^2;
    sc = (P.m*P.sigma_b/(P.D2*V))^2;
    for k = 1:numel(P.t)
        S = Rw*F(:, :, k)*Rw.' + Ra*diag([sa, sc])*Ra.'*P.t(k)^2;
        [U, E] = eig((S + S.')/2);
        r = sqrt(sum((sqrt(max(diag(E), 0)).*(U.'*U*P.Z)).^2, 1));
        if median(r) >= W/2
            T(i) = P.t(k);
            Ls(i) = v(i)*T(i);
            break;
        end
    end
end
end
