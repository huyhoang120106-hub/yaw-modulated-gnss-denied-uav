function F = a1_floor_dryden(sigma, L, V, t)
%A1_FLOOR_DRYDEN Wind-prediction floor of the 2D Dryden gust of WPN_DRYDEN2 (stage A1, C1).
%   F = A1_FLOOR_DRYDEN(sigma, L, V, t): 2 x 2 x numel(t) covariance (along, across the
%   mean wind) of the integral over [0, t] of the gust started from a zero state, i.e. the
%   part not predictable from the gust state at 0. sigma = sigma_u = sigma_v, L the spatial
%   scale (L_u = L_v), V the convection (air) speed. The spatial shaping filters of
%   WPN_DRYDEN2 become time filters dx/dt = V A x + noise of intensity V q B B'; the integral
%   y' = C x is appended and the covariance from zero is computed by Van Loan's method.
blocks = {struct('A', -1/L, 'B', 1, 'C', 1), ...
    struct('A', [0, 1; -1/L^2, -2/L], 'B', [0; 1], 'C', [1/L^2, sqrt(3)/L])};
nx = 3;
A = zeros(nx);
Q = zeros(nx);
C = zeros(2, nx);
k = 0;
for a = 1:2
    b = blocks{a};
    n = numel(b.B);
    P = reshape(-(kron(eye(n), b.A) + kron(b.A, eye(n)))\reshape(b.B*b.B.', [], 1), n, n);
    q = sigma^2/(b.C*P*b.C.');      % spatial white-noise intensity (as WPN_DRYDEN2)
    ix = k + (1:n);
    A(ix, ix) = V*b.A;
    Q(ix, ix) = V*q*(b.B*b.B.');
    C(a, ix) = b.C;
    k = k + n;
end
Fa = [A, zeros(nx, 2); C, zeros(2)];
Qa = blkdiag(Q, zeros(2));
na = nx + 2;
F = zeros(2, 2, numel(t));
for i = 1:numel(t)
    M = expm([-Fa, Qa; zeros(na), Fa.']*t(i));
    Pa = M(na + 1:end, na + 1:end).'*M(1:na, na + 1:end);
    F(:, :, i) = (Pa(nx + 1:end, nx + 1:end) + Pa(nx + 1:end, nx + 1:end).')/2;
end
end
