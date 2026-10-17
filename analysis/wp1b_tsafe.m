function T = wp1b_tsafe(s, widths, kind)
%WP1B_TSAFE Safe flight time: first time the position bound reaches the corridor half-width.
%   T = WP1B_TSAFE(s, widths, kind), s from WP1B_SERIES, widths [m]. PLAN.md:
%   T_safe is the time at which the bound exceeds the corridor width; here the
%   bound is the position PCRB alone (no FTE: no controller in a CRB study):
%     kind 'rms'  sqrt(P_NN + P_EE) (the WP1b metric)
%     kind '95'   2.45 x the larger principal std (95 % of a 2-D Gaussian lies
%                 within 2.45 sigma along the worse axis; conservative)
%   Linear interpolation between the 1 s samples; Inf if the bound stays below the
%   width over the analysed outage, 0 if it is already above it at t_loss.
switch kind
    case 'rms'
        y = s.rms;
    case '95'
        y = 2.45*s.max;
    otherwise
        error('wp1b_tsafe:kind', 'Unknown kind ''%s''.', kind);
end
T = zeros(size(widths));
for i = 1:numel(widths)
    j = find(y >= widths(i), 1, 'first');
    if isempty(j)
        T(i) = Inf;
    elseif j == 1
        T(i) = 0;
    else
        a = (widths(i) - y(j - 1))/(y(j) - y(j - 1));
        T(i) = s.t(j - 1) + a*(s.t(j) - s.t(j - 1));
    end
end
end
