function Phi = wpr_jac(x, g, em)
%WPR_JAC Error transition of the WP-R model over one step: Phi = I + F dt.
%   Phi = WPR_JAC(x, g, em), x (23 x 1), g gyro reading (3 x 1). F is the
%   Jacobian of the continuous model of WPR_FX at x (first order in dt, as
%   P2D_EKF_PREDICT): the Phase 2 terms with the corrected rates, plus
%     th wrt c: -R J r,  th wrt bgz: R J c,  psi wrt s: -r,  psi wrt bgz: -(1 - s),
%     v wrt kd: R (-|vr| D2 diag(vr))/m,
%   J = [0 -1; 1 0], r = g_z - bgz.
dt = em.dt;
r = g(3) - x(12);
c2 = x(20:21);
wxy = g(1:2) - c2*r - x(10:11);
s = x(19);
R = rot2d(x(7));
vr = R.'*(x(3:4) - x(13:14) - x(15:16));
[fd, A, Dk] = drag_jac(vr, x(22:23), em);
F = zeros(23);
F(1:2, 3:4) = eye(2);
F(3:4, 5:6) = em.g*eye(2);
M = R*A*R.'/em.m;
F(3:4, 3:4) = M;
F(3:4, 7) = R*([-fd(2); fd(1)] - A*[-vr(2); vr(1)])/em.m;
F(3:4, 13:14) = -M;
F(3:4, 15:16) = -M;
F(3:4, 22:23) = R*Dk/em.m;
RS = [R(:, 2), -R(:, 1)];
F(5:6, 7) = -R*wxy;
F(5:6, 10:11) = -RS;
F(5:6, 12) = RS*c2;
F(5:6, 20:21) = -RS*r;
F(7, 12) = -(1 - s);
F(7, 19) = -r;
F(15:16, 15:16) = -eye(2)/em.gust_tau;
F(17:18, 17:18) = em.F0(17:18, 17:18);
Phi = eye(23) + F*dt;
end

function [fd, A, Dk] = drag_jac(vr, kd, em)
% Drag with D2 diag(kd), its Jacobian A wrt vr and Dk wrt kd.
dm = em.drag;
dm.D2 = em.drag.D2*diag(kd);
sp = sqrt(vr.'*vr);
if sp > em.jac_floor
    [fd, A] = p2d_drag(vr, dm);
else
    fd = p2d_drag(vr, dm);
    A = -dm.D1;
end
Dk = -sp*em.drag.D2*diag(vr);
end
