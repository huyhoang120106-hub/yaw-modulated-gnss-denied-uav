function [a, s] = gauss_markov_coeffs(dt, tau, sigma)
%GAUSS_MARKOV_COEFFS Exact discretisation of a first-order Gauss-Markov process.
%   [a, s] = GAUSS_MARKOV_COEFFS(dt, tau, sigma) for dx/dt = -x/tau + noise with
%   stationary standard deviation sigma (Ornstein-Uhlenbeck): one step of dt is
%   x(k+1) = a*x(k) + s*n(k), n standard normal, a = exp(-dt/tau),
%   s = sigma*sqrt(1 - a^2). Used for the Phase 2 gust (PLAN.md: OU gust) and
%   the GNSS error.
a = exp(-dt/tau);
s = sigma*sqrt(1 - a^2);
end
