function ref = p2d_reference(t, q, policy, t_loss, amp, rate)
%P2D_REFERENCE Reference of the 2D prototype at time t.
%   ref = P2D_REFERENCE(t, q, policy, t_loss, amp, rate), q = p.proto2d,
%   ref = [p; v; a; psi; psi_dot] (8x1), N-E.
%   Before t_loss (same for every policy): hover at the origin, a figure-eight
%   (Gerono lemniscate, half width q.traj.amp) between q.traj.t_start and
%   q.traj.t_stop with a heading manoeuvre psi0 + yaw_amp*sin(k*phi), phi the
%   path phase, then hover. The path phase phi(s) = 2*pi*(s - sin(2*pi*s)/(2*pi)),
%   s = (t - t_start)/T, starts and ends with zero rate, so the reference is smooth.
%   From t_loss on: hold the origin; heading YAW_POLICY(policy, t - t_loss, ...).
tr = q.traj;
ref = zeros(8, 1);
ref(7) = q.psi0;
if t >= tr.t_start && t < tr.t_stop
    T = tr.t_stop - tr.t_start;
    s = (t - tr.t_start)/T;
    phi = 2*pi*s - sin(2*pi*s);
    dphi = 2*pi*(1 - cos(2*pi*s))/T;
    ddphi = (2*pi)^2*sin(2*pi*s)/T^2;
    A = tr.amp;
    ref(1:2) = A*[sin(phi); sin(2*phi)/2];
    ref(3:4) = A*[cos(phi); cos(2*phi)]*dphi;
    ref(5:6) = A*([-sin(phi); -2*sin(2*phi)]*dphi^2 + [cos(phi); cos(2*phi)]*ddphi);
    k = tr.yaw_cycles;
    ref(7) = q.psi0 + tr.yaw_amp*sin(k*phi);
    ref(8) = tr.yaw_amp*k*cos(k*phi)*dphi;
elseif t >= t_loss
    [ref(7), ref(8)] = yaw_policy(policy, t - t_loss, q.psi0, amp, rate);
end
end
