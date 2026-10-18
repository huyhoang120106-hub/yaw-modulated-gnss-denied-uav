function [x, P] = wpr_init(acc0, mag0, gnss0, em)
%WPR_INIT Initial state and covariance of the WP-R estimators (23 states).
%   [x, P] = WPR_INIT(acc0, mag0, gnss0, em): P2D_EKF_INIT for the Phase 2 part,
%   then s = 0, c = 0, kd = 1 with the priors em.sig0.s, .c, .kd (independent).
ix = wpr_index();
[x18, P18] = p2d_ekf_init(acc0, mag0, gnss0, em);
x = zeros(ix.n, 1);
x(1:18) = x18;
x(ix.kd) = 1;
P = zeros(ix.n);
P(1:18, 1:18) = P18;
P(ix.s, ix.s) = em.sig0.s^2;
P(ix.c, ix.c) = em.sig0.c^2*eye(2);
P(ix.kd, ix.kd) = em.sig0.kd^2*eye(2);
end
