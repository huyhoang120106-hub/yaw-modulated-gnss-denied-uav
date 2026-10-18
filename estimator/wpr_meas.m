function [h, H, Rm] = wpr_meas(x, em, kind)
%WPR_MEAS Measurement models of the WP-R estimators (23 states).
%   [h, H, Rm] = WPR_MEAS(x, em, 'accmag'): accelerometer x, y and magnetometer
%     heading, h = [f_d(R'(v - wbar - wg); D2 diag(kd))/m + ba; psi]; Rm = em.R_am
%     (no drag-model term: the drag error is the state kd).
%   [h, H, Rm] = WPR_MEAS(x, em, 'gnss'): h = p + beta, Rm = em.R_gnss.
switch kind
    case 'accmag'
        R = rot2d(x(7));
        vr = R.'*(x(3:4) - x(13:14) - x(15:16));
        dm = em.drag;
        dm.D2 = em.drag.D2*diag(x(22:23));
        sp = sqrt(vr.'*vr);
        if sp > em.jac_floor
            [fd, A] = p2d_drag(vr, dm);
        else
            fd = p2d_drag(vr, dm);
            A = -dm.D1;
        end
        h = [fd/em.m + x(8:9); x(7)];
        H = zeros(3, numel(x));
        G = A*R.'/em.m;
        H(1:2, 3:4) = G;
        H(1:2, 7) = -A*[-vr(2); vr(1)]/em.m;
        H(1:2, 8:9) = eye(2);
        H(1:2, 13:14) = -G;
        H(1:2, 15:16) = -G;
        H(1:2, 22:23) = -sp*em.drag.D2*diag(vr)/em.m;
        H(3, 7) = 1;
        Rm = em.R_am;
    case 'gnss'
        h = x(1:2) + x(17:18);
        H = zeros(2, numel(x));
        H(1:2, 1:2) = eye(2);
        H(1:2, 17:18) = eye(2);
        Rm = em.R_gnss;
    otherwise
        error('wpr_meas:kind', 'Unknown measurement ''%s''.', kind);
end
end
