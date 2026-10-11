function [psi, psi_dot] = yaw_reference(t, ref, policy)
%YAW_REFERENCE Commanded heading and heading rate for a yaw policy.
%   [psi, psi_dot] = YAW_REFERENCE(t, ref, policy) with policy.type one of
%     'fixed'    psi = psi0
%     'path'     psi follows the path tangent (ref.psi_path)
%     'sinusoid' psi = psi0 + amp*sin(2*pi*t/period)
%     'spin'     psi = psi0 + rate*t
%   If policy.switch_time is set, policy.after (another policy) takes over
%   from that time on.

if isfield(policy, 'switch_time') && ~isempty(policy.switch_time) && t >= policy.switch_time
    [psi, psi_dot] = yaw_reference(t, ref, policy.after);
    return;
end

switch policy.type
    case 'fixed'
        psi = policy.psi0;
        psi_dot = 0;
    case 'path'
        psi = ref.psi_path;
        psi_dot = ref.psi_path_dot;
    case 'sinusoid'
        w = 2*pi/policy.period;
        psi = policy.psi0 + policy.amp*sin(w*t);
        psi_dot = policy.amp*w*cos(w*t);
    case 'spin'
        psi = policy.psi0 + policy.rate*t;
        psi_dot = policy.rate;
    otherwise
        error('yaw_reference:policy', 'Unknown yaw policy ''%s''.', policy.type);
end
psi = wrap_to_pi(psi);
end
