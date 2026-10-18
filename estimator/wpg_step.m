function [x, P] = wpg_step(x, P, gyro, z_am, z_gnss, em, opt)
%WPG_STEP One step of the WP-G estimators (G1, G2, G3, G3c).
%   [x, P] = WPG_STEP(x, P, gyro, z_am, z_gnss, em, opt), x (23 or 25 x 1).
%   The first 23 states and the model are those of WPR_EKF_STEP (E0). Options:
%     opt.gust_avg  true: G1 accelerometer model, WPG_DRAG_UT with Sigma_gust =
%                   R' P_wg R (predicted gust covariance in the body frame): the
%                   predicted acceleration uses the gust-averaged drag and the
%                   noise gets the gust-induced drag covariance Rg/m^2; the
%                   Jacobian stays E0's. false: E0's accelerometer model.
%     opt.tau_w     with 25 states (G2, G3): anchor a = x(24:25), constant; the mean
%                   wind reverts to it, dw/dt = -(w - a)/tau_w (+ E0's noise).
%     opt.consider  state indices with zero gain (Schmidt; G3: kd, G3c: kd and c).
%   With opt.gust_avg false, 23 states and no consider this is WPR_EKF_STEP.
ix = wpr_index();
n = numel(x);
Phi = eye(n);
Phi(1:23, 1:23) = wpr_jac(x(1:23), gyro, em);
x(1:23) = wpr_fx(x(1:23), gyro, em);
Q = zeros(n);
Q(1:23, 1:23) = em.Qd;
if n == 25
    dt = em.dt;
    a = x(24:25);
    w0 = x(ix.wbar);
    x(ix.wbar) = w0 - dt*(w0 - a)/opt.tau_w;
    % the WPR_FX step left wbar unchanged; its Jacobian rows get the reversion
    Phi(ix.wbar, :) = Phi(ix.wbar, :) - (dt/opt.tau_w)*(Phi(ix.wbar, :) - Phi(24:25, :));
end
P = Phi*P*Phi.' + Q;
P = (P + P.')/2;
[h, H, Rm] = wpr_meas(x(1:23), em, 'accmag');
H = [H, zeros(3, n - 23)];
if opt.gust_avg
    R = rot2d(x(ix.psi));
    vr = R.'*(x(ix.v) - x(ix.wbar) - x(ix.wg));
    dm = em.drag;
    dm.D2 = em.drag.D2*diag(x(ix.kd));
    Sig = R.'*P(ix.wg, ix.wg)*R;
    [fbar, Rg] = wpg_drag_ut(vr, Sig, dm);
    h(1:2) = fbar/em.m + x(ix.ba);
    Rm(1:2, 1:2) = Rm(1:2, 1:2) + Rg/em.m^2;
end
r = z_am - h;
r(3) = wrap_pi(r(3));
[x, P] = update(x, P, r, H, Rm, opt.consider);
if ~isempty(z_gnss)
    [h, H, Rm] = wpr_meas(x(1:23), em, 'gnss');
    H = [H, zeros(2, n - 23)];
    [x, P] = update(x, P, z_gnss - h, H, Rm, opt.consider);
end
end

function [x, P] = update(x, P, r, H, Rm, consider)
% Kalman update in Joseph form; rows of the gain in consider set to zero.
PHt = P*H.';
K = PHt/(H*PHt + Rm);
K(consider, :) = 0;
x = x + K*r;
IKH = eye(numel(x)) - K*H;
P = IKH*P*IKH.' + K*Rm*K.';
P = (P + P.')/2;
end
