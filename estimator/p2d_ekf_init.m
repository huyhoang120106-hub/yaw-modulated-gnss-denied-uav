function [x, P] = p2d_ekf_init(acc0, mag0, gnss0, em)
%P2D_EKF_INIT Phase 2 EKF state and covariance from the first measurements.
%   [x, P] = P2D_EKF_INIT(acc0, mag0, gnss0, em). The vehicle starts in hover:
%   v = 0, heading = magnetometer, position = GNSS fix, tilt = the thrust that
%   balances the measured drag (theta = -R acc0/g), mean wind = minus the
%   air-relative velocity that produces the measured drag (P2D_DRAG_INVERSE),
%   gust, biases and GNSS error zero.
%   P is the covariance of these errors to first order. With b the bias,
%   n the accelerometer noise, u = b + n, g0 the gust at t = 0, A the drag
%   Jacobian at the estimate and errors taken as estimate minus truth:
%     d_ba = -b,  d_th = -R u/g,  d_wbar = g0 - R A^-1 m u + (drag-model error),
%     d_wg = -g0,  d_p = beta + n_gnss,  d_beta = -beta.
%   em.sig0.wbar is the drag-model part of the mean-wind error.
ix = p2d_ekf_index();
s0 = em.sig0;
x = zeros(ix.n, 1);
x(ix.psi) = mag0;
R = rot2d(mag0);
x(ix.p) = gnss0;
x(ix.th) = -R*acc0/em.g;
vr = p2d_drag_inverse(em.m*acc0, em.drag, em.drag_inverse_iter);
x(ix.wbar) = -R*vr;
[~, A] = p2d_drag(vr, em.drag);

P = zeros(ix.n);
P(ix.p, ix.p) = (s0.gnss_gm^2 + s0.gnss_white^2)*eye(2);
P(ix.beta, ix.beta) = s0.gnss_gm^2*eye(2);
P(ix.p, ix.beta) = -s0.gnss_gm^2*eye(2);
P(ix.beta, ix.p) = -s0.gnss_gm^2*eye(2);
P(ix.v, ix.v) = s0.v^2*eye(2);
P(ix.psi, ix.psi) = s0.psi^2;
P(ix.bg, ix.bg) = s0.bg^2*eye(3);
% accelerometer bias, tilt and wind from the same accelerometer sample
Sb = s0.ba^2*eye(2);
Su = Sb + s0.acc^2*eye(2);
Gt = -R/em.g;                       % d_th = Gt u
Gw = -R*(A\eye(2))*em.m;            % d_wbar = Gw u + g0
Sg = em.gust_sigma^2*eye(2);
P(ix.ba, ix.ba) = Sb;
P(ix.th, ix.th) = Gt*Su*Gt.';
P(ix.wbar, ix.wbar) = Gw*Su*Gw.' + Sg + s0.wbar^2*eye(2);
P(ix.wg, ix.wg) = Sg;
P(ix.th, ix.ba) = -Gt*Sb;
P(ix.wbar, ix.ba) = -Gw*Sb;
P(ix.wbar, ix.th) = Gw*Su*Gt.';
P(ix.wbar, ix.wg) = -Sg;
P(ix.ba, ix.th) = P(ix.th, ix.ba).';
P(ix.ba, ix.wbar) = P(ix.wbar, ix.ba).';
P(ix.th, ix.wbar) = P(ix.wbar, ix.th).';
P(ix.wg, ix.wbar) = P(ix.wbar, ix.wg).';
end
