function [h, H, Rm] = p2d_ekf_meas(x, em, kind)
%P2D_EKF_MEAS Measurement models of the Phase 2 EKF.
%   [h, H, Rm] = P2D_EKF_MEAS(x, em, 'accmag'): accelerometer x, y and
%     magnetometer heading, h = [f_d(R'(v - wbar - wg))/m + ba; psi] (3x1).
%     Rm = em.R_am plus the drag-model error (em.drag_rel_sigma |f_d|/m)^2 on
%     the accelerometer axes: the estimator's drag is known only to within
%     +/- p.drag.est_rel_error.
%   [h, H, Rm] = P2D_EKF_MEAS(x, em, 'gnss'): GNSS position, h = p + beta, Rm = em.R_gnss.
n = numel(x);
switch kind
    case 'accmag'
        R = rot2d(x(7));
        vr = R.'*(x(3:4) - x(13:14) - x(15:16));
        [fd, A] = p2d_drag(vr, em.drag);
        h = [fd/em.m + x(8:9); x(7)];
        H = zeros(3, n);
        G = A*R.'/em.m;
        H(1:2, 3:4) = G;
        H(1:2, 7) = -A*[-vr(2); vr(1)]/em.m;
        H(1:2, 8:9) = eye(2);
        H(1:2, 13:14) = -G;
        H(1:2, 15:16) = -G;
        H(3, 7) = 1;
        Rm = em.R_am;
        sd2 = em.drag_rel_sigma^2*(fd.'*fd)/em.m^2;
        Rm(1, 1) = Rm(1, 1) + sd2;
        Rm(2, 2) = Rm(2, 2) + sd2;
    case 'gnss'
        h = x(1:2) + x(17:18);
        H = zeros(2, n);
        H(1:2, 1:2) = eye(2);
        H(1:2, 17:18) = eye(2);
        Rm = em.R_gnss;
    otherwise
        error('p2d_ekf_meas:kind', 'Unknown measurement ''%s''.', kind);
end
end
