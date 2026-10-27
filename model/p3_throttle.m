function w = p3_throttle(u, pl)
%P3_THROTTLE Steady rotor speed [rad/s] of throttle u (0..1) of a table platform (SK8).
%   w = P3_THROTTLE(u, pl): the T-Motor RPM column, piecewise linear in u; below the
%   first row linear from 0 at u = 0 (criterion, amendment 3). The truth rotor speed
%   follows w with the first-order lag of P3_DERIV.
tb = pl.tab;
u = min(max(u(:), 0), 1);
w = interp1([0, tb.u], [0, tb.w], u);
end
