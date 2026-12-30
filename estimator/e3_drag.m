function [fd, Ab, Fkd, vr] = e3_drag(v, R, wb, wg, D2, kd)
%E3_DRAG Body drag of E0-3D's model (E3_EKF_STEP).
% body drag of E0's model at the NED airspeed vr = v - [wb; 0] - wg, its Jacobian Ab
% (d fd / d v_rb) and the kd columns Fkd (d fd / d kd)
vr = v - [wb; 0] - wg;
vb = R.'*vr;
nv = sqrt(vb.'*vb);
Dk = D2*diag(kd);
fd = -nv*(Dk*vb);
if nv > 1e-9
    Ab = -Dk*(nv*eye(3) + (vb*vb.')/nv);
else
    Ab = zeros(3);
end
Fkd = -diag(diag(D2).*nv.*vb);
end

