function G = tws_gramian(p, t, cs, wind_model, mag)
%TWS_GRAMIAN Observability Gramian of the TWS model along one manoeuvre.
%   G = TWS_GRAMIAN(p, t, cs, wind_model, mag), t = TWS_PARAMS(p), cs one of
%   t.cases, wind_model 'const' | 'ramp', mag 'none' | 'hanoi' | '60'.
%   Hover at the Phase 1 point (OBS_HOVER_POINT) in its wind for t.gram_T:
%     heading  fixed (cs.sweep false) or the Phase 1 alternating sweep, with
%              the hover trim attitude and thrust at every step and the body
%              rates from consecutive attitudes (as OBS_EMPIRICAL_GRAMIAN);
%     thrust   the trim thrust times (1 + t.mod_a sin(2 pi t.mod_f t)) when
%              cs.modulated (the vehicle then oscillates, open loop).
%   Each state j is perturbed by +/-t.gram_eps and the open-loop responses
%   (inputs unchanged, RK4 of TWS_F) give
%     W = sum_k dY_k' dY_k dt / (4 eps^2),  dY_k(:, j) = y_k(x0 + eps e_j) - y_k(x0 - eps e_j),
%   outputs: accelerometer, barometer, q'q, and the magnetometer unless mag
%   is 'none', each divided by p.analysis.gramian.y_sigma.
%   G.W, G.eig (ascending), G.x0, G.names, G.sensors, G.thrust, G.psi, G.z
%   (nominal altitude -p_D along the manoeuvre, for the cost of the modulation),
%   G.Ws.(sensor) the part of W from each sensor (W = sum), for re-weighting.
a = p.analysis;
ys = a.gramian.y_sigma;
mdl = obs_model_params(p);
sensors = {'acc', 'baro', 'qnorm'};
scale = [ys.acc*ones(3, 1); ys.baro; ys.qnorm];
if ~strcmp(mag, 'none')
    mdl.B = tws_mag(t, mag);
    sensors{end+1} = 'mag';
    scale = [scale; ys.mag*ones(3, 1)];
end
names = tws_state_names(wind_model);
n = numel(names);
dt = t.gram_dt;
N = round(t.gram_T/dt);
hp = obs_hover_point(p);
w = hp.x0(17:19);
bg = hp.x0(14:16);
amp = 0;
if cs.sweep
    amp = p.yaw.amp;
end

tt = (0:N)*dt;
psi = zeros(1, N+1);
qn = zeros(4, N+1);
T = zeros(1, N+1);
for k = 1:N+1
    psi(k) = obs_yaw_profile(tt(k), a.hover_yaw, amp, p.yaw.rate);
    [R, T(k)] = obs_trim_attitude(mdl, w, psi(k), a.trim_tol, a.trim_maxit);
    qn(:, k) = rot2quat_hamilton(R);
    if k > 1 && qn(:, k).'*qn(:, k-1) < 0
        qn(:, k) = -qn(:, k);
    end
end
if cs.modulated
    T = T.*(1 + t.mod_a*sin(2*pi*t.mod_f*tt));
end
omega = zeros(3, N);
for k = 1:N
    dq = quat_mult([qn(1, k); -qn(2:4, k)], qn(:, k+1));
    s = norm(dq(2:4));
    omega(:, k) = 2*atan2(s, dq(1))*dq(2:4)/max(s, eps)/dt;
end

x0 = hp.x0;
x0(7:10) = qn(:, 1);
if n > 19
    x0 = [x0; zeros(3, 1)];
end
ny = numel(scale);
Yp = zeros(ny, N);
Yd = zeros(ny, N, n);
z = zeros(1, N);
for j = 0:n
    for sgn = [1, -1]
        if j == 0 && sgn < 0
            continue;
        end
        x = x0;
        if j > 0
            x(j) = x(j) + sgn*t.gram_eps;
        end
        for k = 1:N
            u.omega_m = omega(:, k) + bg;
            u.T = T(k);
            if j == 0
                z(k) = -x(3);
            else
                y = obs_h(x(1:19), u, mdl, sensors)./scale;
                if sgn > 0
                    Yp(:, k) = y;
                else
                    Yd(:, k, j) = Yp(:, k) - y;
                end
            end
            x = rk4(x, u, mdl, dt);
        end
    end
end
rows.acc = 1:3;
rows.baro = 4;
rows.qnorm = 5;
rows.mag = 6:8;
W = zeros(n);
for i = 1:numel(sensors)
    r = rows.(sensors{i});
    Ws = zeros(n);
    for k = 1:N
        D = reshape(Yd(r, k, :), numel(r), n);
        Ws = Ws + (D.'*D)*dt;
    end
    Ws = 0.5*(Ws + Ws.')/(4*t.gram_eps^2);
    G.Ws.(sensors{i}) = Ws;
    W = W + Ws;
end

G.W = W;
G.eig = sort(eig(W));
G.x0 = x0;
G.names = names;
G.sensors = sensors;
G.thrust = T;
G.psi = psi;
G.t = tt;
G.z = z;
end

function x = rk4(x, u, mdl, dt)
k1 = tws_f(x, u, mdl);
k2 = tws_f(x + 0.5*dt*k1, u, mdl);
k3 = tws_f(x + 0.5*dt*k2, u, mdl);
k4 = tws_f(x + dt*k3, u, mdl);
x = x + dt/6*(k1 + 2*k2 + 2*k3 + k4);
end
