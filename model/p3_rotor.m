function [T, Q, c] = p3_rotor(Om, pl)
%P3_ROTOR Rotor thrust, torque magnitude and motor-interference fraction at rotor speeds.
%   [T, Q, c] = P3_ROTOR(Om, pl), Om rotor speeds [rad/s] (column), pl a P3_PARAMS platform:
%   - pl.tab empty (Iris, PX4 motor model): T = kT Om^2, Q = kQ Om^2, c = Om^2 / w_max^2;
%   - pl.tab (SK8, T-Motor bench table): T, Q and the current I piecewise linear in Om
%     through the table rows; outside the table they scale as Om^2 from the nearest row
%     (criterion, amendment 3); c = I / I(100% throttle).
%   c is the per-rotor fraction of the full-throttle motor interference (P3_MAG uses mean(c)).
if isempty(pl.tab)
    T = pl.kT*Om.^2;
    Q = pl.kQ*Om.^2;
    c = Om.^2/pl.w_max^2;
    return;
end
tb = pl.tab;
w = min(max(Om(:), tb.w(1)), tb.w(end));
sc = (Om(:)./w).^2;
% piecewise linear in the table rows (same values as interp1, written out for speed)
nw = numel(tb.w);
i = min(max(sum(w >= tb.w(:).', 2), 1), nw - 1);
a = (w - tb.w(i).')./(tb.w(i + 1).' - tb.w(i).');
T = sc.*(tb.T(i).' + a.*(tb.T(i + 1).' - tb.T(i).'));
Q = sc.*(tb.Q(i).' + a.*(tb.Q(i + 1).' - tb.Q(i).'));
c = sc.*(tb.I(i).' + a.*(tb.I(i + 1).' - tb.I(i).'))/tb.I(end);
T = T(:);
Q = Q(:);
c = c(:);
end
