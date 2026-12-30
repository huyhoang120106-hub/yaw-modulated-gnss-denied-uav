function [fd, Ab, Fkd, vr] = e3x_drag(v, R, w3, dm, kd, jac_floor)
%E3X_DRAG Body drag of e3x, the mixed law of P3_DERIV with the drag scale kd on the D terms:
%   fd = -(d0 + D1k vb + |vb| D2k vb), D1k = D1 diag(kd), D2k = D2 diag(kd), vb = R' vr, vr = v - w3
%   (w3 = total NED wind, mean + gust, 3x1). Ab = d fd / d vb = -(D1k + D2k(|vb| I + vb vb'/|vb|)) for
%   |vb| > jac_floor, else -D1k; Fkd = d fd / d kd = -(D1 + |vb| D2) diag(vb). vr is the NED airspeed.
vr = v - w3;
vb = R.'*vr;
nv = sqrt(vb.'*vb);
K = diag(kd);
D1k = dm.D1*K;
D2k = dm.D2*K;
fd = -(dm.d0 + D1k*vb + nv*(D2k*vb));
if nv > jac_floor
    Ab = -(D1k + D2k*(nv*eye(3) + (vb*vb.')/nv));
else
    Ab = -D1k;
end
Fkd = -(dm.D1 + nv*dm.D2)*diag(vb);
end
