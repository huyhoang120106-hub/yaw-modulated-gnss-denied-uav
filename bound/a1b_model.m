function M = a1b_model(P, post)
%A1B_MODEL Linearised fused INS + drag + Dryden + bias model of stage A1b (A1b_criteria.md).
%   M = A1B_MODEL(P, post): discrete model at step P.dt for straight flight at ground velocity
%   P.v0 (2x1, N-E) in mean wind P.wbar. post = true after t_loss (thermal accelerometer
%   ramp active, no GNSS). States (21): p 1:2, v 3:4, tilt 5:6, b_a 7:8, thermal rate c 9:10,
%   gyro bias 11:12, Dryden gust 13:15, mean wind 16:17, drag scale 18:19, GNSS error 20:21.
%   Returns M.Phi, M.Qd, M.Ha, M.Ra (accelerometer), M.Hg, M.Rg (GNSS), M.n.
%   P fields: g, m, D2 (2x2), v0, wbar, sigma (gust std), L (Dryden scale), V_min,
%   acc_nd, gyro_nd [densities], q_bg [rad/s/sqrt(s)], gm_sigma, gm_tau, gnss_white, dt,
%   flags gust_off, imu_off; optional scale_on (stage A1c): 4 more states (22:25), the
%   horizontal accelerometer scale / cross-axis matrix, entering y_a as S_a f0. Optional D1
%   (2x2, stage B1-diag V3): linear drag law D1 v_a instead of the quadratic one. Optional
%   mixed = true (stage B1g): drag D1 v_a + D2 |v_a| v_a (diagonal D1, D2); states 18:19 are
%   delta D1 and two states delta D2 are appended (M.iD2).
n = 21;
scale = isfield(P, 'scale_on') && P.scale_on;
if scale
    n = 25;
end
mixed = isfield(P, 'mixed') && P.mixed;
if mixed
    iD2 = n + (1:2);                % stage B1g: delta D2 appended; 18:19 = delta D1
    n = n + 2;
end
va = P.v0 - P.wbar;
V = max(norm(va), P.V_min);
s = norm(va);
A = -P.D2*(s*eye(2) + (va*va.')/max(s, eps));
Feps = -P.D2*diag(s*va);
lin_law = isfield(P, 'D1') && ~isempty(P.D1) && ~mixed;
if mixed
    A = -(P.D1 + P.D2*(s*eye(2) + (va*va.')/max(s, eps)));   % stage B1g: D1 v + D2 |v| v
    Feps = -diag(va);               % d drag / d delta D1 (diagonal D1)
    FD2 = -s*diag(va);              % d drag / d delta D2
end
if lin_law
    A = -P.D1;                      % stage B1-diag V3: linear drag law D1 v_a (oracle)
    Feps = -P.D1*diag(va);
end
rw = P.wbar/max(norm(P.wbar), eps);
if norm(P.wbar) < eps
    rw = [1; 0];
end
Rw = [rw, [-rw(2); rw(1)]];
Vg = V;
if isfield(P, 'V_gust') && ~isempty(P.V_gust)
    Vg = P.V_gust;                  % gust time scale of a filter design (A1c item c)
end
[Ag, Qg, Cg] = gust(P.sigma, P.L, Vg);
F = zeros(n);
F(1:2, 3:4) = eye(2);
F(3:4, 3:4) = A/P.m;
F(3:4, 5:6) = P.g*eye(2);
F(3:4, 13:15) = -A/P.m*Rw*Cg;
F(3:4, 16:17) = -A/P.m;
F(3:4, 18:19) = Feps/P.m;
if mixed
    F(3:4, iD2) = FD2/P.m;
end
F(5:6, 11:12) = -eye(2);
if post
    F(7:8, 9:10) = eye(2);
end
F(13:15, 13:15) = Ag;
F(20:21, 20:21) = -eye(2)/P.gm_tau;
Qc = zeros(n);
Qc(5:6, 5:6) = P.gyro_nd^2*eye(2)*(1 - P.imu_off);
Qc(11:12, 11:12) = P.q_bg^2*eye(2)*(1 - P.imu_off);
Qc(13:15, 13:15) = Qg*(1 - P.gust_off);
Qc(20:21, 20:21) = 2*P.gm_sigma^2/P.gm_tau*eye(2);
Mx = expm([-F, Qc; zeros(n), F.']*P.dt);
M.Phi = Mx(n + 1:end, n + 1:end).';
M.Qd = M.Phi*Mx(1:n, n + 1:end);
M.Qd = (M.Qd + M.Qd.')/2;
M.Ha = zeros(2, n);
M.Ha(:, 3:4) = A/P.m;
M.Ha(:, 7:8) = eye(2);
M.Ha(:, 13:15) = -A/P.m*Rw*Cg;
M.Ha(:, 16:17) = -A/P.m;
M.Ha(:, 18:19) = Feps/P.m;
if mixed
    M.Ha(:, iD2) = FD2/P.m;
end
M.Ra = (P.acc_nd^2/P.dt*(1 - P.imu_off) + 1e-12)*eye(2);
M.Hg = zeros(2, n);
M.Hg(:, 1:2) = eye(2);
M.Hg(:, 20:21) = eye(2);
if scale
    f0 = -P.D2*(s*va)/P.m;          % nominal horizontal specific force (drag / m)
    if lin_law
        f0 = -P.D1*va/P.m;
    end
    if mixed
        f0 = -(P.D1*va + s*P.D2*va)/P.m;
    end
    M.Ha(:, 22:25) = [f0(1) f0(2) 0 0; 0 0 f0(1) f0(2)];
end
M.Rg = P.gnss_white^2*eye(2);
M.n = n;
if mixed
    M.iD2 = iD2;
end
M.Cg = Cg;
end

function [A, Q, C] = gust(sigma, L, V)
% Dryden shaping filters of WPN_DRYDEN2 as time filters at convection speed V.
A = zeros(3);
Q = zeros(3);
C = zeros(2, 3);
bl = {struct('A', -1/L, 'B', 1, 'C', 1), struct('A', [0, 1; -1/L^2, -2/L], 'B', [0; 1], 'C', [1/L^2, sqrt(3)/L])};
k = 0;
for a = 1:2
    b = bl{a};
    m = numel(b.B);
    Pz = reshape(-(kron(eye(m), b.A) + kron(b.A, eye(m)))\reshape(b.B*b.B.', [], 1), m, m);
    q = sigma^2/(b.C*Pz*b.C.');
    ix = k + (1:m);
    A(ix, ix) = V*b.A;
    Q(ix, ix) = V*q*(b.B*b.B.');
    C(a, ix) = b.C;
    k = k + m;
end
end
