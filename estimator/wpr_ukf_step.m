function [x, P] = wpr_ukf_step(x, P, gyro, z_am, z_gnss, em, ut)
%WPR_UKF_STEP One step of the WP-R unscented Kalman filter (E6), additive noise.
%   [x, P] = WPR_UKF_STEP(x, P, gyro, z_am, z_gnss, em, ut), ut.alpha, .beta,
%   .kappa: scaled unscented transform, lambda = alpha^2 (n + kappa) - n.
%   Time update: sigma points of (x, P) through WPR_FX, plus em.Qd. Accelerometer
%   and heading: sigma points of the predicted (x, P) through WPR_HX (heading
%   innovation wrapped), plus em.R_am. GNSS (linear): Kalman update.
n = numel(x);
lam = ut.alpha^2*(n + ut.kappa) - n;
Wm = [lam/(n + lam), repmat(1/(2*(n + lam)), 1, 2*n)];
Wc = Wm;
Wc(1) = Wc(1) + 1 - ut.alpha^2 + ut.beta;
X = sigma(x, P, n + lam);
X = wpr_fx(X, gyro, em);
x = X*Wm.';
dX = X - x;
P = (dX.*Wc)*dX.' + em.Qd;
P = (P + P.')/2;
X = sigma(x, P, n + lam);
Z = wpr_hx(X, em);
z = Z*Wm.';
dZ = Z - z;
Pzz = (dZ.*Wc)*dZ.' + em.R_am;
Pxz = ((X - x).*Wc)*dZ.';
K = Pxz/Pzz;
r = z_am - z;
r(3) = wrap_pi(r(3));
x = x + K*r;
P = P - K*Pzz*K.';
P = (P + P.')/2;
if ~isempty(z_gnss)
    [h, H, Rm] = wpr_meas(x, em, 'gnss');
    PHt = P*H.';
    K = PHt/(H*PHt + Rm);
    x = x + K*(z_gnss - h);
    IKH = eye(n) - K*H;
    P = IKH*P*IKH.' + K*Rm*K.';
    P = (P + P.')/2;
end
end

function X = sigma(x, P, c)
% 2n + 1 sigma points x, x +/- columns of chol(c P)'.
[L, flag] = chol(c*P, 'lower');
if flag ~= 0
    [V, E] = eig((P + P.')/2);
    L = V*diag(sqrt(c*max(diag(E), 0)));
end
X = [x, x + L, x - L];
end
