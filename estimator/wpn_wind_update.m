function [x, P] = wpn_wind_update(x, P, zw, Rw)
%WPN_WIND_UPDATE Wind pseudo-measurement of WP-N in the 23-state filter (WPR_INDEX).
%   [x, P] = WPN_WIND_UPDATE(x, P, zw, Rw): h = w_bar + w_g (states 13:14 + 15:16),
%   zw (2x1) the wind estimate of the DOB or the NN, Rw (2x2) its noise; Joseph form.
H = zeros(2, numel(x));
H(:, 13:14) = eye(2);
H(:, 15:16) = eye(2);
PHt = P*H.';
K = PHt/(H*PHt + Rw);
x = x + K*(zw - x(13:14) - x(15:16));
IKH = eye(numel(x)) - K*H;
P = IKH*P*IKH.' + K*Rw*K.';
P = (P + P.')/2;
end
