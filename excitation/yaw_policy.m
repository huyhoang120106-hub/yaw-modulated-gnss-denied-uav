function [psi, psi_dot] = yaw_policy(policy, t, psi0, amp, rate)
%YAW_POLICY Heading reference of a yaw-excitation policy (PLAN.md Phase 2).
%   [psi, psi_dot] = YAW_POLICY(policy, t, psi0, amp, rate), t = time since the
%   excitation started (t < 0 gives psi0):
%     'fixed'        psi = psi0
%     'oneway'       psi = psi0 + rate*t; the net rotation grows (gyro scale
%                    factor error accumulates in the heading)
%     'alternating'  psi = psi0 + amp*tri(t): up to +amp, down to -amp, back to
%                    psi0; period 4*amp/rate, zero net rotation over a period,
%                    and for amp = pi the mean of R(psi) over a period is zero
%                    (PLAN.md C1 conditions)
%   Angles are not wrapped.
if t < 0
    psi = psi0;
    psi_dot = 0;
    return;
end
switch policy
    case 'fixed'
        psi = psi0;
        psi_dot = 0;
    case 'oneway'
        psi = psi0 + rate*t;
        psi_dot = rate;
    case 'alternating'
        s = mod(t*rate/amp, 4);
        if s <= 1
            psi = psi0 + amp*s;
            psi_dot = rate;
        elseif s <= 3
            psi = psi0 + amp*(2 - s);
            psi_dot = -rate;
        else
            psi = psi0 + amp*(s - 4);
            psi_dot = rate;
        end
    otherwise
        error('yaw_policy:policy', 'Unknown yaw policy ''%s''.', policy);
end
end
