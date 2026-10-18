function ref = wpr_reference(t, q, w, t_loss)
%WPR_REFERENCE Reference of the WP-R path at time t: ref = [p; v; a; psi; psi_dot] (8x1).
%   ref = WPR_REFERENCE(t, q, w, t_loss), q = p.proto2d, w = WPR_PARAMS(p).
%   Before w.t_straight: the Phase 2 reference (P2D_REFERENCE: hover, figure-eight
%   with its heading manoeuvre). From w.t_straight: straight along w.course,
%   minimum-jerk speed-up from rest to w.V over w.T_ramp, then constant speed.
%   Heading: q.psi0 until t_loss, then YAW_POLICY(w.policy) with w.yaw_amp, w.yaw_rate.
%   Optional w.pre_sweep_start (WP-C2 H1): from that time on, the heading is
%   YAW_POLICY(w.policy) started there, during the GNSS phase too (it overrides the
%   figure-eight heading pattern; with a whole number of sweep periods before
%   t_loss the post-loss heading is unchanged).
if t < w.t_straight
    ref = p2d_reference(t, q, 'fixed', t_loss, w.yaw_amp, w.yaw_rate);
    ref = pre_sweep(ref, t, q, w);
    return;
end
T = w.T_ramp;
V = w.V;
tau = (t - w.t_straight)/T;
if tau < 1
    d = V*T*(2.5*tau^4 - 3*tau^5 + tau^6);
    sp = V*(10*tau^3 - 15*tau^4 + 6*tau^5);
    ac = V/T*(30*tau^2 - 60*tau^3 + 30*tau^4);
else
    d = V*T/2 + V*(t - w.t_straight - T);
    sp = V;
    ac = 0;
end
u = [cos(w.course); sin(w.course)];
ref = zeros(8, 1);
ref(1:2) = d*u;
ref(3:4) = sp*u;
ref(5:6) = ac*u;
[ref(7), ref(8)] = yaw_policy(w.policy, t - t_loss, q.psi0, w.yaw_amp, w.yaw_rate);
ref = pre_sweep(ref, t, q, w);
end

function ref = pre_sweep(ref, t, q, w)
% Heading sweep started at w.pre_sweep_start (absent: no change).
if isfield(w, 'pre_sweep_start') && t >= w.pre_sweep_start
    [ref(7), ref(8)] = yaw_policy(w.policy, t - w.pre_sweep_start, q.psi0, w.yaw_amp, w.yaw_rate);
end
end
