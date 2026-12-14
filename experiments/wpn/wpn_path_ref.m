function ref = wpn_path_ref(t, P)
%WPN_PATH_REF Reference [p; v; a; psi; psi_dot] (8x1, N-E) of a WPN_TRAIN_PATH path at t.
ref = zeros(8, 1);
ref(7) = P.psi0;
tau = t - P.hover;
if tau <= 0
    return;
end
s = min(tau/P.ramp, 1);
e = 10*s^3 - 15*s^4 + 6*s^5;
de = (30*s^2 - 60*s^3 + 30*s^4)/P.ramp;
dde = (60*s - 180*s^2 + 120*s^3)/P.ramp^2;
if s >= 1
    de = 0;
    dde = 0;
end
f = P.vc*tau + sum(P.A.*(sin(P.om*tau + P.ph) - sin(P.ph)), 2);
df = P.vc + sum(P.A.*P.om.*cos(P.om*tau + P.ph), 2);
ddf = -sum(P.A.*P.om.^2.*sin(P.om*tau + P.ph), 2);
ref(1:2) = P.scale*e*f;
ref(3:4) = P.scale*(de*f + e*df);
ref(5:6) = P.scale*(dde*f + 2*de*df + e*ddf);
end
