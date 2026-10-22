function [psi, r] = wps_heading(pol, t, t_loss, t_det, psi0)
%WPS_HEADING Heading reference of a WP-S policy at time t (analysis/decision_criterion_wps.md).
%   [psi, r] = WPS_HEADING(pol, t, t_loss, t_det, psi0), pol from WPS_POLICIES,
%   t_det the loss detection time. Before t_det:
%     P0, P1  psi0
%     P2      one alternating cycle (+amp, -amp, back, at pol.rate) starting at
%             n pol.T, n = 1, 2, ...
%     P3      alternating +/-amp at pol.pre_rate from t = 0
%     P4, H1  psi0 until t_loss - pol.L (warning / known loss), then alternating at
%             pol.rate
%   Only P4 and H1 read t_loss before t_det. From t_det: P0 psi0; the others
%   alternate at pol.rate, starting from the heading and direction of the reference
%   at t_det (phase-continuous; a policy at psi0 starts upwards).
%   r = d psi/dt of the reference. Angles are not wrapped.
if t < t_det || strcmp(pol.kind, 'P0')
    [psi, r] = pre(pol, t, t_loss, psi0);
    return;
end
[pd, rd] = pre(pol, t_det, t_loss, psi0);
o = (pd - psi0)/pol.amp;
if rd < 0
    s0 = 2 - o;
elseif o >= 0
    s0 = o;
else
    s0 = 4 + o;
end
[psi, r] = yaw_policy('alternating', s0*pol.amp/pol.rate + t - t_det, psi0, pol.amp, pol.rate);
end

function [psi, r] = pre(pol, t, t_loss, psi0)
psi = psi0;
r = 0;
switch pol.kind
    case {'P0', 'P1'}
    case 'P2'
        n = floor(t/pol.T);
        tau = t - n*pol.T;
        if n >= 1 && tau < 4*pol.amp/pol.rate
            [psi, r] = yaw_policy('alternating', tau, psi0, pol.amp, pol.rate);
        end
    case 'P3'
        [psi, r] = yaw_policy('alternating', t, psi0, pol.amp, pol.pre_rate);
    case {'P4', 'H1'}
        [psi, r] = yaw_policy('alternating', t - (t_loss - pol.L), psi0, pol.amp, pol.rate);
    otherwise
        error('wps_heading:kind', 'Unknown policy kind ''%s''.', pol.kind);
end
end
