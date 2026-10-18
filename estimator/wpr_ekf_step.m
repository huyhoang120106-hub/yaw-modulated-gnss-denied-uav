function [x, P, xp, Pp] = wpr_ekf_step(x, P, gyro, z_am, z_gnss, em, consider)
%WPR_EKF_STEP One step of the WP-R EKF: time update, then the measurement updates.
%   [x, P, xp, Pp] = WPR_EKF_STEP(x, P, gyro, z_am, z_gnss, em, consider)
%   gyro (3x1) drives the step (WPR_FX, WPR_JAC); z_am = [acc x; acc y; heading]
%   (3x1); z_gnss (2x1) or [] (none). xp, Pp: the predicted state and covariance
%   (for the RTS smoother). consider (optional): state indices with zero gain
%   (Schmidt consider filter, E3); the Joseph form keeps P consistent for any gain.
if nargin < 7
    consider = [];
end
Phi = wpr_jac(x, gyro, em);
x = wpr_fx(x, gyro, em);
P = Phi*P*Phi.' + em.Qd;
P = (P + P.')/2;
xp = x;
Pp = P;
[h, H, Rm] = wpr_meas(x, em, 'accmag');
r = z_am - h;
r(3) = wrap_pi(r(3));
[x, P] = update(x, P, r, H, Rm, consider);
if ~isempty(z_gnss)
    [h, H, Rm] = wpr_meas(x, em, 'gnss');
    [x, P] = update(x, P, z_gnss - h, H, Rm, consider);
end
end

function [x, P] = update(x, P, r, H, Rm, consider)
% Kalman update in Joseph form; rows of the gain in consider are set to zero.
PHt = P*H.';
K = PHt/(H*PHt + Rm);
K(consider, :) = 0;
x = x + K*r;
IKH = eye(numel(x)) - K*H;
P = IKH*P*IKH.' + K*Rm*K.';
P = (P + P.')/2;
end
