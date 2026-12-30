function [h, H] = e3p_meas(kind, x, em)
%E3P_MEAS Measurement models and their error-state Jacobians of e3p (E0P_spec.md Sections 5, 6).
%   [h, H] = E3P_MEAS(kind, x, em), error definition of E3P_INDEX (left-multiplied attitude):
%     'mag'   h = R' mI + mB (body field, gauss, 3 x 1)           H 3 x 23 (th, mi, mb)
%     'grav'  h = R' [0 0 -1] (unit specific-force direction)     H 3 x 23 (th)
%     'drag'  h = predicted body x, y specific force (2 x 1):  a_i = -0.5 rho/BCOEF v_i |v| - MCOEF' v_i, v = R' [v_N - w_N, v_E - w_E, v_D]
%             (3D norm, zero vertical wind, elliptic blend of BCOEF_x, BCOEF_y when both exceed 1 kg/m^2, the blend and rho held constant
%             in H as PX4 does; no accel-bias column)             H 2 x 23 (th, v, w)
ix = em.ix;
R = quat2rot_hamilton(x(ix.nq));
switch kind
    case 'mag'
        mi = x(ix.nmi);
        h = R.'*mi + x(ix.nmb);
        H = zeros(3, ix.n);
        H(:, ix.th) = R.'*skew(mi);
        H(:, ix.mi) = R.';
        H(:, ix.mb) = eye(3);
    case 'grav'
        u = [0; 0; -1];
        h = R.'*u;
        H = zeros(3, ix.n);
        H(:, ix.th) = R.'*skew(u);
    case 'drag'
        wv = [x(ix.nw); 0];
        u = x(ix.nv) - wv;
        vb = R.'*u;
        vn = norm(vb);
        bx = em.bcoef(1);
        by = em.bcoef(2);
        if bx > 1 && by > 1
            if vn > eps
                bi = norm([vb(1)/bx; vb(2)/by])/norm(vb(1:2));
            else
                bi = 1/max(bx, by);
            end
            bi = [bi; bi];
        else
            bi = [(bx > 1)/bx; (by > 1)/by];
        end
        mc = max(em.mcoef*sqrt(em.rho/em.rho0), 0);
        rr = max(em.rho, em.rho_min);
        h = zeros(2, 1);
        D = zeros(2, 3);                          % d a_i / d vb
        for i = 1:2
            h(i) = -0.5*rr*bi(i)*vb(i)*vn - mc*vb(i);
            ei = zeros(1, 3);
            ei(i) = 1;
            D(i, :) = -0.5*rr*bi(i)*vn*ei - mc*ei;
            if vn > eps
                D(i, :) = D(i, :) - 0.5*rr*bi(i)*vb(i)*vb.'/vn;
            end
        end
        H = zeros(2, ix.n);
        H(:, ix.th) = D*R.'*skew(u);
        H(:, ix.v) = D*R.';
        Rw = R.';
        H(:, ix.w) = -D*Rw(:, 1:2);
    otherwise
        error('e3p_meas:kind', 'unknown measurement "%s"', kind);
end
end

function S = skew(v)
S = [0, -v(3), v(2); v(3), 0, -v(1); -v(2), v(1), 0];
end
