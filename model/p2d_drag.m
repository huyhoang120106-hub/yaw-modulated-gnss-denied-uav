function [f, A] = p2d_drag(vr, dm)
%P2D_DRAG Horizontal rotor drag on the vehicle, body x-y, and its Jacobian.
%   [f, A] = P2D_DRAG(vr, dm), vr = R'(v - w) the body-frame air-relative
%   velocity (2x1), dm.d0 (2x1), dm.D1, dm.D2 (2x2), horizontal rows of p.drag:
%     f = -(d0 + D1 vr + D2 |vr| vr)                       [N]  (CB eq. (5))
%     A = df/dvr = -(D1 + D2 (|vr| I + vr vr'/|vr|))       [N s/m]
s = sqrt(vr(1)^2 + vr(2)^2);
f = -(dm.d0 + dm.D1*vr + s*(dm.D2*vr));
if nargout > 1
    if s > 0
        A = -(dm.D1 + dm.D2*(s*eye(2) + (vr*vr.')/s));
    else
        A = -dm.D1;
    end
end
end
