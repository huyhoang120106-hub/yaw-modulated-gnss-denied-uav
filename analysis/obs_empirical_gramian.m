function G = obs_empirical_gramian(p, hp, amp)
%OBS_EMPIRICAL_GRAMIAN Empirical observability Gramian of a hover with a yaw sweep.
%   G = OBS_EMPIRICAL_GRAMIAN(p, hp, amp) hovers at the equilibrium of hp in
%   its wind while the heading follows OBS_YAW_PROFILE with amplitude amp at
%   rate p.yaw.rate for one period 4*p.yaw.amp/p.yaw.rate (amp = 0: fixed
%   heading over the same time). At every step the attitude and thrust are
%   the hover trim for the current heading; body rates come from consecutive
%   attitudes. With symmetric horizontal drag (D_x = D_y) the thrust line
%   stays fixed and the vehicle turns about it; with D_x ~= D_y the drag,
%   and so the trim tilt, changes with the heading relative to the wind.
%   Each state j is perturbed by +/-eps and the open-loop responses
%   (inputs unchanged, RK4) give
%       W = sum_k dY_k' * dY_k * dt / (4 eps^2),  dY_k(:, j) = y_k(x0 + eps e_j) - y_k(x0 - eps e_j),
%   with the outputs p.analysis.gramian.sensors divided by y_sigma.
%   G.W, G.eig (ascending), G.t, G.psi, G.tilt (trim tilt along the profile).

a = p.analysis;
ga = a.gramian;
mdl = obs_model_params(p);
dt = ga.dt;
T_end = 4*p.yaw.amp/p.yaw.rate;
N = round(T_end/dt);
n = numel(hp.x0);
w = hp.x0(17:19);
bg = hp.x0(14:16);

% Nominal inputs from the trim along the yaw profile.
t = (0:N)*dt;
psi = zeros(1, N+1);
qn = zeros(4, N+1);
T = zeros(1, N+1);
tilt = zeros(1, N+1);
for k = 1:N+1
    psi(k) = obs_yaw_profile(t(k), a.hover_yaw, amp, p.yaw.rate);
    [R, T(k)] = obs_trim_attitude(mdl, w, psi(k), a.trim_tol, a.trim_maxit);
    tilt(k) = acos(R(3, 3));
    qn(:, k) = rot2quat_hamilton(R);
    if k > 1 && qn(:, k).'*qn(:, k-1) < 0
        qn(:, k) = -qn(:, k);
    end
end
omega = zeros(3, N);
for k = 1:N
    dq = quat_mult([qn(1, k); -qn(2:4, k)], qn(:, k+1));
    s = norm(dq(2:4));
    omega(:, k) = 2*atan2(s, dq(1))*dq(2:4)/max(s, eps)/dt;
end

scale = output_scale(ga);
x0 = hp.x0;
x0(7:10) = qn(:, 1);
ny = numel(scale);
Yp = zeros(ny, n, N);
Ym = zeros(ny, n, N);
for j = 1:n
    for sgn = [1, -1]
        x = x0;
        x(j) = x(j) + sgn*ga.eps;
        for k = 1:N
            u.omega_m = omega(:, k) + bg;
            u.T = T(k);
            y = obs_h(x, u, mdl, ga.sensors)./scale;
            if sgn > 0
                Yp(:, j, k) = y;
            else
                Ym(:, j, k) = y;
            end
            x = rk4(x, u, mdl, dt);
        end
    end
end
W = zeros(n);
for k = 1:N
    dY = Yp(:, :, k) - Ym(:, :, k);
    W = W + (dY.'*dY)*dt;
end
W = 0.5*(W + W.')/(4*ga.eps^2);

G.W = W;
G.eig = sort(eig(W));
G.t = t;
G.psi = psi;
G.tilt = tilt;
G.amp = amp;
G.thrust = T;
end

function x = rk4(x, u, mdl, dt)
k1 = obs_f(x, u, mdl);
k2 = obs_f(x + 0.5*dt*k1, u, mdl);
k3 = obs_f(x + 0.5*dt*k2, u, mdl);
k4 = obs_f(x + dt*k3, u, mdl);
x = x + dt/6*(k1 + 2*k2 + 2*k3 + k4);
end

function s = output_scale(ga)
s = [];
for i = 1:numel(ga.sensors)
    switch ga.sensors{i}
        case 'gps'
            s = [s; ga.y_sigma.gps*ones(3, 1)]; %#ok<AGROW>
        case 'baro'
            s = [s; ga.y_sigma.baro]; %#ok<AGROW>
        case 'acc'
            s = [s; ga.y_sigma.acc*ones(3, 1)]; %#ok<AGROW>
        case 'mag'
            s = [s; ga.y_sigma.mag*ones(3, 1)]; %#ok<AGROW>
        case 'qnorm'
            s = [s; ga.y_sigma.qnorm]; %#ok<AGROW>
    end
end
end
