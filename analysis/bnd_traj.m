function tr = bnd_traj(p, b, cs, tg)
%BND_TRAJ Kinematic trajectory of a WP1 case on the time grid tg (row, s from 0).
%   tr = BND_TRAJ(p, b, cs, tg), b = BND_PARAMS(p), cs.traj one of
%     'hover'      hold the origin, heading 0
%     'sweep'      hover + alternating yaw sweep (+/-p.yaw.amp at p.yaw.rate)
%                  for cs.T_sweep s after t_loss, then hold the heading (M2)
%     'excursion'  hover + sustained tilt excursions of cs.angle: horizontal
%                  acceleration g tan(angle) for +2 s, -4 s, +2 s along N
%                  (pitch), then along E (roll), repeated (M3)
%     'stopgo'     straight North, 4 m/s, every 10 s decelerate 2 m/s^2 for 2 s
%                  to rest and accelerate back (M1)
%     'straight'   straight North at b.traj.V
%     'circle'     radius b.traj.R at b.traj.V (turning right)
%     'fig8'       figure-eight of two circles of radius b.traj.R at b.traj.V
%     'aggressive' speed 5 +/- 2 m/s and course rate up to 0.4 rad/s
%     'outback'    straight 30 s, 180 deg turn of radius b.traj.ob_R, straight back (E)
%   cs.heading 'nose' (yaw = course) or 'fixed' (yaw 0); hover cases use 0.
%   Before t_loss - b.t_lead: the Phase 2 manoeuvre with GNSS (P2D_REFERENCE:
%   figure-eight with a +/-90 deg yaw manoeuvre, then hover at the origin).
%   Path cases then accelerate along the start course over b.t_lead (minimum
%   jerk) to their speed at t_loss; the path starts its curvature at t_loss.
%   Altitude constant (p.wind.altitude). Returns tr.t, tr.p, tr.v, tr.a (3 x N,
%   NED), tr.psi, tr.feas (over [t_loss, t_loss + b.T_metric]: max |a| and
%   vertical excursion; the bank angle needs the trim, BND_NOMINAL).
q = p.proto2d;
t_loss = b.t_loss;
t0 = t_loss - b.t_lead;
N = numel(tg);
P = zeros(3, N);
V = zeros(3, N);
A = zeros(3, N);
psi = zeros(1, N);
pre = tg < t0;
for k = find(pre)
    r = p2d_reference(tg(k), q, 'fixed', Inf, 0, 0);
    P(1:2, k) = r(1:2);
    V(1:2, k) = r(3:4);
    A(1:2, k) = r(5:6);
    psi(k) = r(7);
end
post = ~pre;
tau = tg(post) - t_loss;
switch cs.traj
    case {'hover', 'sweep', 'excursion'}
        [Pp, Vp, Ap] = hover_motion(b, cs, tau);
        P(:, post) = Pp;
        V(:, post) = Vp;
        A(:, post) = Ap;
        if strcmp(cs.traj, 'sweep')
            for i = find(tau >= 0)
                tt = min(tau(i), cs.T_sweep);
                psi_i = yaw_policy('alternating', tt, q.psi0, b.traj.sweep_amp, b.traj.sweep_rate);
                idx = find(post);
                psi(idx(i)) = psi_i;
            end
        end
    otherwise
        [Pp, Vp, Ap, chi] = path_motion(b, cs, tau);
        P(:, post) = Pp;
        V(:, post) = Vp;
        A(:, post) = Ap;
        if strcmp(cs.heading, 'nose')
            psi(post) = chi;
        end
end
P(3, :) = -p.wind.altitude;
tr.t = tg;
tr.p = P;
tr.v = V;
tr.a = A;
tr.psi = psi;
win = tg >= t_loss - 1e-9 & tg <= t_loss + b.T_metric + 1e-9;
tr.feas.acc = max(sqrt(sum(A(:, win).^2, 1)));
tr.feas.vert = max(abs(P(3, win) - P(3, find(win, 1))));
tr.win = win;
end

function [P, V, A] = hover_motion(b, cs, tau)
% Hover at the origin; M3 adds the tilt excursions after t_loss.
n = numel(tau);
P = zeros(3, n);
V = zeros(3, n);
A = zeros(3, n);
if ~strcmp(cs.traj, 'excursion')
    return;
end
a0 = 9.80665*tan(cs.angle);
h = b.traj.ex_hold;
T8 = 4*h + b.traj.smooth;                   % one axis: +h, -2h, +h, then the last step settles
pat = [0, h, 3*h, 4*h];                     % switch times inside an axis block
sgn = [1, -1, 1];
ax = zeros(1, n);
ay = zeros(1, n);
for i = 1:n
    t = tau(i);
    if t < 0
        continue;
    end
    cyc = mod(t, 2*T8);
    axis_e = cyc >= T8;
    tc = cyc - axis_e*T8;
    u = 0;
    for j = 1:3
        u = u + sgn(j)*(smooth_step(tc - pat(j), b.traj.smooth) - smooth_step(tc - pat(j+1), b.traj.smooth));
    end
    if axis_e
        ay(i) = a0*u;
    else
        ax(i) = a0*u;
    end
end
A(1:2, :) = [ax; ay];
[P, V] = integrate_acc(A, tau);
end

function [P, V, A, chi] = path_motion(b, cs, tau)
% Path by speed V(t) and course rate chi'(t), integrated finely; lead-in for
% tau in [-t_lead, 0): straight along course0, speed 0 -> V(0) (minimum jerk).
tl = b.t_lead;
h = 0.01;
tf = (-tl:h:max(tau) + h);
n = numel(tf);
spd = zeros(1, n);
dspd = zeros(1, n);
crate = zeros(1, n);
[V0, ~, ~] = profile(b, cs, 0);
for i = 1:n
    t = tf(i);
    if t < 0
        s = (t + tl)/tl;
        spd(i) = V0*(10*s^3 - 15*s^4 + 6*s^5);
        dspd(i) = V0*(30*s^2 - 60*s^3 + 30*s^4)/tl;
    else
        [spd(i), dspd(i), crate(i)] = profile(b, cs, t);
    end
end
chi = b.traj.course0 + cumtrapz(tf, crate);
Pf = [cumtrapz(tf, spd.*cos(chi)); cumtrapz(tf, spd.*sin(chi)); zeros(1, n)];
Vf = [spd.*cos(chi); spd.*sin(chi); zeros(1, n)];
Af = [dspd.*cos(chi) - spd.*crate.*sin(chi); dspd.*sin(chi) + spd.*crate.*cos(chi); zeros(1, n)];
P = interp1(tf, Pf.', tau, 'linear').';
V = interp1(tf, Vf.', tau, 'linear').';
A = interp1(tf, Af.', tau, 'linear').';
chi = interp1(tf, chi, tau, 'linear');
% before the lead-in (tau < -tl): at rest at the origin
before = tau < -tl;
P(:, before) = 0;
V(:, before) = 0;
A(:, before) = 0;
chi(before) = b.traj.course0;
end

function [spd, dspd, crate] = profile(b, cs, t)
% Speed, its rate and the course rate of a path at tau = t >= 0.
tr = b.traj;
switch cs.traj
    case 'straight'
        spd = tr.V; dspd = 0; crate = 0;
    case 'circle'
        spd = tr.V; dspd = 0;
        crate = tr.V/tr.R*smooth_step(t - 1, 2);
    case 'fig8'
        spd = tr.V; dspd = 0;
        T8 = 2*(2*pi*tr.R/tr.V);
        k = tr.fig8_smooth;
        crate = tr.V/tr.R*tanh(k*sin(2*pi*t/T8))/tanh(k);
    case 'aggressive'
        spd = tr.V + tr.aggr_dV*sin(2*pi*t/tr.aggr_TV);
        dspd = tr.aggr_dV*2*pi/tr.aggr_TV*cos(2*pi*t/tr.aggr_TV);
        crate = tr.aggr_rate*sin(2*pi*t/tr.aggr_Tc);
    case 'stopgo'
        c = mod(t, tr.sg_period);
        k = floor(t/tr.sg_period);
        t1 = tr.sg_period - 2*tr.sg_T;      % start of the stop
        % speed: cruise, then down to 0 over sg_T, then up over sg_T (smoothed ramps)
        u = smooth_ramp(c - t1, tr.sg_T, tr.smooth) - smooth_ramp(c - t1 - tr.sg_T, tr.sg_T, tr.smooth);
        spd = tr.sg_V*(1 - u);
        du = (smooth_step(c - t1, tr.smooth) - smooth_step(c - t1 - tr.sg_T, tr.smooth) ...
            - smooth_step(c - t1 - tr.sg_T, tr.smooth) + smooth_step(c - t1 - 2*tr.sg_T, tr.smooth))/tr.sg_T;
        dspd = -tr.sg_V*du;
        crate = 0;
        if k < 0
            spd = tr.sg_V; dspd = 0;
        end
    case 'outback'
        spd = tr.V; dspd = 0;
        Tt = pi*tr.ob_R/tr.V;
        crate = tr.V/tr.ob_R*(smooth_step(t - tr.ob_out, b.traj.smooth) ...
            - smooth_step(t - tr.ob_out - Tt, b.traj.smooth));
    otherwise
        error('bnd_traj:case', 'Unknown trajectory ''%s''.', cs.traj);
end
end

function y = smooth_step(t, T)
% 0 -> 1 over [0, T], minimum-jerk shape (C2).
s = min(max(t/T, 0), 1);
y = 10*s.^3 - 15*s.^4 + 6*s.^5;
end

function y = smooth_ramp(t, L, T)
% Integral of a smoothed unit step, normalised: 0 before 0, (t)/L after, 1 after L
% (ramp of length L whose corners are smoothed over T).
y = (ramp_int(t, T) - ramp_int(t - L, T))/L;
end

function y = ramp_int(t, T)
% Integral of SMOOTH_STEP from -inf to t.
s = min(max(t/T, 0), 1);
y = T*(2.5*s.^4 - 3*s.^5 + s.^6) + max(t - T, 0);
end

function [P, V] = integrate_acc(A, tau)
% Velocity and position from acceleration (starting at rest at the origin at tau = 0).
V = zeros(size(A));
P = zeros(size(A));
for i = 2:numel(tau)
    dt = tau(i) - tau(i-1);
    V(:, i) = V(:, i-1) + 0.5*(A(:, i) + A(:, i-1))*dt;
    P(:, i) = P(:, i-1) + 0.5*(V(:, i) + V(:, i-1))*dt;
end
end
