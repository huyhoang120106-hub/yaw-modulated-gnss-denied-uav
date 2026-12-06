function D = wpn_dryden2(V, h, sigma_u, L)
%WPN_DRYDEN2 Horizontal Dryden gust (MIL-F-8785C, u and v forms of DRYDEN3_DISC), one step h.
%   D = WPN_DRYDEN2(V, h, sigma_u, L), V the convection speed (>= V_min applied by the
%   caller), sigma_u = sigma_v, L = L_u = L_v (low altitude). Gust state x (3x1) of the
%   shaping filters in the SPATIAL variable (distance flown through the gust field), so
%   the state keeps its meaning when V changes:
%     u: 1/(1 + L d/ds)                        (state 1)
%     v: (1 + sqrt(3) L d/ds)/(1 + L d/ds)^2   (states 2, 3),
%   one step = the distance V h. At constant V this equals the time-domain filters with
%   T = L/V (DRYDEN3_DISC); with a time-domain state the gust jumps when V changes.
%   x(k+1) = D.Phi x + D.L n, n standard normal (3x1); gust in the mean-wind frame
%   (along, across) = D.C x. D.P0: stationary covariance of x (independent of V); D.V
%   the speed used.
%   D.L is the Cholesky factor of the step covariance, or its symmetric square root
%   when that is numerically singular.
D.Phi = zeros(3);
D.L = zeros(3);
D.C = zeros(2, 3);
D.P0 = zeros(3);
D.V = V;
T = L;                              % spatial length scale
ds = V*h;                           % distance per step
k = 0;
for a = 1:2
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
    qv = sigma_u^2/(C*P*C.');
    M = expm([-A, qv*(B*B.'); zeros(n), A.']*ds);
    Phi = M(n + 1:end, n + 1:end).';
    Qd = Phi*M(1:n, n + 1:end);
    Qd = (Qd + Qd.')/2;
    ix = k + (1:n);
    D.Phi(ix, ix) = Phi;
    [Lc, bad] = chol(Qd + 1e-300*eye(n), 'lower');
    if bad
        % numerically singular step covariance (short step, long T): symmetric square root
        [U, E] = eig(Qd);
        Lc = U*diag(sqrt(max(diag(E), 0)));
    end
    D.L(ix, ix) = Lc;
    D.C(a, ix) = C;
    D.P0(ix, ix) = qv*P;
    k = k + n;
end
end
