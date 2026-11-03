function w = p3_speed(T, pl)
%P3_SPEED Rotor speed [rad/s] that gives thrust T [N] (inverse of P3_ROTOR's thrust).
%   w = P3_SPEED(T, pl): Iris w = sqrt(T / kT); table platform (SK8) piecewise linear in the
%   table rows, Om^2 scaling outside them (as P3_ROTOR / P3_TRIM).
T = max(T(:), 0);
if isempty(pl.tab)
    w = sqrt(T/pl.kT);
    return;
end
tb = pl.tab;
Tc = min(max(T, tb.T(1)), tb.T(end));
nt = numel(tb.T);
i = min(max(sum(Tc >= tb.T(:).', 2), 1), nt - 1);
a = (Tc - tb.T(i).')./(tb.T(i + 1).' - tb.T(i).');
w = (tb.w(i).' + a.*(tb.w(i + 1).' - tb.w(i).')).*sqrt(T./Tc);
w(T == 0) = 0;
w = w(:);
end
