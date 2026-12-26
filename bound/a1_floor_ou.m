function F = a1_floor_ou(sigma, tau, t)
%A1_FLOOR_OU Wind-prediction floor, one Ornstein-Uhlenbeck wind axis (stage A1, C1).
%   F = A1_FLOOR_OU(sigma, tau, t): variance of the integral over [0, t] of the
%   unpredictable part of an OU wind (stationary std sigma, time constant tau) given its
%   value at 0:  F = sigma^2 [2 tau t - tau^2 (3 - 4 exp(-t/tau) + exp(-2 t/tau))].
%   Short times (2 sigma^2 / (3 tau)) t^3, long times 2 sigma^2 tau t.
x = t/tau;
F = sigma^2*tau^2*(2*x - (3 - 4*exp(-x) + exp(-2*x)));
small = x < 1e-3;
F(small) = 2*sigma^2/(3*tau)*t(small).^3.*(1 - x(small)/4);   % series, avoids cancellation
end
