function D = dryden3_disc(V, dt, wd)
%DRYDEN3_DISC Exact discretization of the 3-axis Dryden shaping filters (MIL-F-8785C).
%   D = DRYDEN3_DISC(V, dt, wd), V the convection speed (>= wd.V_min applied by the
%   caller), dt the step, wd = P3_PARAMS(p).wind. The gust state x (5x1) evolves as
%   x(k+1) = D.Phi x(k) + D.L n(k), n standard normal (5x1); the gust in the
%   mean-wind frame (along, across, down) is D.C x. The filters are written in the
%   SPATIAL variable s (distance flown through the gust field), so the state keeps its
%   meaning when V changes:
%     u: 1/(1 + L_u d/ds)                          (one state)
%     v, w: (1 + sqrt(3) L d/ds)/(1 + L d/ds)^2    (two states; L_v, L_w)
%   each driven by white noise (per unit distance) whose intensity gives the stationary
%   variance sigma^2 (Lyapunov equation); one step is the distance V dt, discretized
%   with Van Loan's matrix exponential. At constant V this equals the time-domain
%   filters with T = L/V; with a time-domain state (output C = [1/T^2, sqrt(3)/T]) the
%   gust jumps when the caller recomputes the discretization for a new V.
%   D.C and D.P0, the stationary covariance of x, do not depend on V; D.V is the speed
%   used. D.L is the Cholesky factor of the step covariance, or a square root
%   from the eigendecomposition (L L' = Qd) when that is numerically singular.
sig = [wd.sigma_u, wd.sigma_v, wd.sigma_w];
Ls = [wd.L_u, wd.L_v, wd.L_w];
D.Phi = zeros(5);
D.L = zeros(5);
D.C = zeros(3, 5);
D.P0 = zeros(5);
D.V = V;
ds = V*dt;                          % distance per step
k = 0;
for a = 1:3
    T = Ls(a);                      % spatial length scale
    if a == 1
        A = -1/T;
        B = 1;
        C = 1;
    else
        A = [0, 1; -1/T^2, -2/T];
        B = [0; 1];
        C = [1/T^2, sqrt(3)/T];
    end
    n = numel(B);
    P = reshape(-(kron(eye(n), A) + kron(A, eye(n)))\reshape(B*B.', [], 1), n, n);
    qv = sig(a)^2/(C*P*C.');
    M = expm([-A, qv*(B*B.'); zeros(n), A.']*ds);
    Phi = M(n + 1:end, n + 1:end).';
    Qd = Phi*M(1:n, n + 1:end);
    Qd = (Qd + Qd.')/2;
    ix = k + (1:n);
    D.Phi(ix, ix) = Phi;
    [Lc, bad] = chol(Qd + 1e-300*eye(n), 'lower');
    if bad
        % numerically singular step covariance (short step, long L): eigendecomposition root
        [U, E] = eig(Qd);
        Lc = U*diag(sqrt(max(diag(E), 0)));
    end
    D.L(ix, ix) = Lc;
    D.C(a, ix) = C;
    D.P0(ix, ix) = qv*P;
    k = k + n;
end
end
