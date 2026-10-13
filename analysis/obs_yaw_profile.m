function [psi, psi_dot] = obs_yaw_profile(t, psi0, amp, rate)
%OBS_YAW_PROFILE Alternating yaw sweep psi0 + amp*tri(t): up to +amp, down to -amp, back.
%   One period lasts 4*amp/rate. amp = 0 gives a fixed heading.
if amp == 0
    psi = psi0;
    psi_dot = 0;
    return;
end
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
end
