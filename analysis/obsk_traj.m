function tr = obsk_traj(p, b, cs, tg)
%OBSK_TRAJ Kinematic trajectory of an OBS-K case on the grid tg (row, s from 0), in the format of
%   BND_TRAJ (tr.t, tr.p, tr.v, tr.a 3 x N NED, tr.psi, tr.feas, tr.win).
%   The path is the ENV pre-loss reference WPR_REFERENCE (b.wpr): hover, the Phase 2 figure-eight
%   with its heading manoeuvre, then straight North at b.V, heading psi0. t_loss = b.t_loss.
%   cs.exc, in [t_loss - cs.T_exc, t_loss] (GNSS on):
%     'none'   (S0) the ENV flight: heading held
%     'yaw'    (S1) alternating heading sweep +/-cs.amp at cs.rate (YAW_POLICY), course unchanged;
%              cs.T_exc a whole number of periods, so the heading is back at psi0 at t_loss
%     'speed'  (S2) ground speed b.V + cs.dV sin(2 pi tau / cs.T) times a minimum-jerk envelope of
%              cs.ramp s at both ends, heading held
%   After t_loss: straight, heading held (not used: the CRB is read at t_loss).
%   tr.feas over the excitation window (the whole pre-loss straight leg for 'none'): acc, vert.
q = p.proto2d;
w = b.wpr;
t_loss = b.t_loss;
t0 = t_loss - cs.T_exc;
N = numel(tg);
P = zeros(3, N);
V = zeros(3, N);
A = zeros(3, N);
psi = zeros(1, N);
for k = 1:N
    r = wpr_reference(tg(k), q, w, Inf);
    P(1:2, k) = r(1:2);
    V(1:2, k) = r(3:4);
    A(1:2, k) = r(5:6);
    psi(k) = q.psi0;
    if tg(k) < w.t_straight
        psi(k) = r(7);              % figure-eight heading manoeuvre (as the ENV flights)
    end
end
u = [cos(w.course); sin(w.course)];
switch cs.exc
    case 'none'
    case 'yaw'
        for k = find(tg >= t0 & tg <= t_loss)
            psi(k) = yaw_policy('alternating', tg(k) - t0, q.psi0, cs.amp, cs.rate);
        end
    case 'speed'
        % fine integration of the speed perturbation dv(tau), added along the course
        h = 1e-3;
        tf = 0:h:cs.T_exc;
        dv = cs.dV*sin(2*pi*tf/cs.T).*env_mj(tf/cs.ramp).*env_mj((cs.T_exc - tf)/cs.ramp);
        dd = cumtrapz(tf, dv);
        da = gradient(dv, h);
        for k = 1:N
            tau = tg(k) - t0;
            if tau <= 0
                continue;
            end
            if tau >= cs.T_exc
                ds = dd(end);
                dvk = 0;
                dak = 0;
            else
                ds = interp1(tf, dd, tau);
                dvk = interp1(tf, dv, tau);
                dak = interp1(tf, da, tau);
            end
            P(1:2, k) = P(1:2, k) + ds*u;
            V(1:2, k) = V(1:2, k) + dvk*u;
            A(1:2, k) = A(1:2, k) + dak*u;
        end
    otherwise
        error('obsk_traj:exc', 'Unknown excitation ''%s''.', cs.exc);
end
P(3, :) = -p.wind.altitude;
tr.t = tg;
tr.p = P;
tr.v = V;
tr.a = A;
tr.psi = psi;
win = tg >= t0 - 1e-9 & tg <= t_loss + 1e-9;
if strcmp(cs.exc, 'none')
    win = tg >= w.t_straight + w.T_ramp - 1e-9 & tg <= t_loss + 1e-9;
end
tr.feas.acc = max(sqrt(sum(A(:, win).^2, 1)));
tr.feas.vert = max(abs(P(3, win) - P(3, find(win, 1))));
tr.win = win;
end

function s = env_mj(x)
% Minimum-jerk envelope: 0 for x <= 0, 1 for x >= 1.
x = min(max(x, 0), 1);
s = 10*x.^3 - 15*x.^4 + 6*x.^5;
end
