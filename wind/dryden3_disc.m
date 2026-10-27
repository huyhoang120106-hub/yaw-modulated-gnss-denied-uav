function D = dryden3_disc(V, dt, wd)
%DRYDEN3_DISC Exact discretization of the 3-axis Dryden shaping filters (MIL-F-8785C).
%   D = DRYDEN3_DISC(V, dt, wd), V the convection speed (>= wd.V_min applied by the
%   caller), dt the step, wd = P3_PARAMS(p).wind. The gust state x (5x1) evolves as
%   x(k+1) = D.Phi x(k) + D.L n(k), n standard normal (5x1); the gust in the
%   mean-wind frame (along, across, down) is D.C x. Per axis, with T = L/V:
%     u: 1/(1 + T s)                      (one state)
%     v, w: (1 + sqrt(3) T s)/(1 + T s)^2 (two states)
%   each driven by white noise whose intensity gives the stationary variance
%   sigma^2 (Lyapunov equation); discretized with Van Loan's matrix exponential.
%   D.V is the speed used.
sig = [wd.sigma_u, wd.sigma_v, wd.sigma_w];
Ls = [wd.L_u, wd.L_v, wd.L_w];
D.Phi = zeros(5);
D.L = zeros(5);
D.C = zeros(3, 5);
D.V = V;
k = 0;
for a = 1:3
    T = Ls(a)/V;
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
    M = expm([-A, qv*(B*B.'); zeros(n), A.']*dt);
    Phi = M(n + 1:end, n + 1:end).';
    Qd = Phi*M(1:n, n + 1:end);
    Qd = (Qd + Qd.')/2;
    ix = k + (1:n);
    D.Phi(ix, ix) = Phi;
    D.L(ix, ix) = chol(Qd + 1e-300*eye(n), 'lower');
    D.C(a, ix) = C;
    k = k + n;
end
end
