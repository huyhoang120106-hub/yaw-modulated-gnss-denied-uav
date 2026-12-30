function nom = bnd_nominal(p, b, cs, m)
%BND_NOMINAL Nominal state and inputs of a WP1 case on the grid 0:b.dt:t_loss + b.T_end.
%   nom = BND_NOMINAL(p, b, cs, m), cs as in BND_TRAJ, m from BND_MODEL_PARAMS.
%   At each grid point the trajectory of BND_TRAJ is trimmed (BND_TRIM) in the
%   mean wind b.w_mean: no wind rate, no gust, nominal drag, zero biases, zero
%   magnetometer and GNSS error. The quaternion sign is kept continuous; the body
%   rate (the gyro input) is the mean of the backward and forward rotation of
%   consecutive attitudes. Returns
%     nom.t (1 x N), nom.x (33 x N, BND_INDEX), nom.T (1 x N), nom.omega (3 x N)
%     nom.tr     the trajectory (BND_TRAJ)
%     nom.bank   angle of the thrust axis from vertical (1 x N) [rad]
%     nom.feas   over [t_loss, t_loss + b.T_metric]: acc, vert (BND_TRAJ), bank
%                (largest), ok (all three within b.feas)
%     nom.cost   energy (mean (T - mg)^2/(mg)^2 + mean |omega|^2), excursion
%                (largest horizontal distance from the position at t_loss) [m]
%     nom.trim_res  largest trim residual [m/s^2]
%   Stage OBS-K: cs.tr_fun (function handle (p, b, cs, tg) -> tr, e.g. OBSK_TRAJ) replaces BND_TRAJ.
I = m.I;
tg = 0:b.dt:b.t_loss + b.T_end + 1e-9;
if isfield(cs, 'tr_fun')
    tr = cs.tr_fun(p, b, cs, tg);
else
    tr = bnd_traj(p, b, cs, tg);
end
N = numel(tg);
x = zeros(I.nx, N);
T = zeros(1, N);
bank = zeros(1, N);
res = zeros(1, N);
qprev = [1; 0; 0; 0];
for k = 1:N
    [R, T(k), res(k)] = bnd_trim(m, tr.v(:, k), tr.a(:, k), b.w_mean, tr.psi(k), b.trim_tol, b.trim_maxit);
    q = rot2quat_hamilton(R);
    q = q(:)/norm(q);
    if q.'*qprev < 0
        q = -q;
    end
    qprev = q;
    x(I.x.p, k) = tr.p(:, k);
    x(I.x.v, k) = tr.v(:, k);
    x(I.x.q, k) = q;
    x(I.x.wm, k) = b.w_mean;
    bank(k) = acos(min(R(3, 3), 1));
end
% body rate: q_{k+1} = q_k * exp(omega dt / 2)
wf = zeros(3, N - 1);
for k = 1:N - 1
    dq = quat_mult([x(I.x.q(1), k); -x(I.x.q(2:4), k)], x(I.x.q, k + 1));
    wf(:, k) = rotvec(dq)/b.dt;
end
omega = zeros(3, N);
omega(:, 1) = wf(:, 1);
omega(:, N) = wf(:, N - 1);
omega(:, 2:N - 1) = 0.5*(wf(:, 1:N - 2) + wf(:, 2:N - 1));
nom.t = tg;
nom.x = x;
nom.T = T;
nom.omega = omega;
nom.tr = tr;
nom.bank = bank;
w = tr.win;
nom.feas.acc = tr.feas.acc;
nom.feas.vert = tr.feas.vert;
nom.feas.bank = max(bank(w));
nom.feas.ok = nom.feas.acc <= b.feas.acc + 1e-9 && nom.feas.vert <= b.feas.vert + 1e-9 ...
    && nom.feas.bank <= b.feas.bank + 1e-9;
mg = m.m*m.g;
nom.cost.energy = mean((T(w) - mg).^2)/mg^2 + mean(sum(omega(:, w).^2, 1));
ph = tr.p(1:2, w);
nom.cost.excursion = max(sqrt(sum((ph - ph(:, 1)).^2, 1)));
nom.trim_res = max(res);
end

function r = rotvec(q)
% Rotation vector of a unit quaternion (shortest rotation).
if q(1) < 0
    q = -q;
end
s = norm(q(2:4));
if s < 1e-12
    r = 2*q(2:4);
else
    r = 2*atan2(s, q(1))*q(2:4)/s;
end
end
