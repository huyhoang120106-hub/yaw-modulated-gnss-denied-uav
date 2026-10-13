function [ts, ys] = smooth_series(t, y, window, step)
%SMOOTH_SERIES Centred moving average over `window` seconds, resampled every `step` seconds.
%   Keeps noisy time series readable and lets dashed line styles render.
dt = t(2) - t(1);
n = max(1, round(window/dt));
ker = ones(1, n)/n;
ys_full = conv(y, ker, 'same');
% Undo the zero-padding bias at both ends.
ys_full = ys_full./conv(ones(size(y)), ker, 'same');
idx = 1:max(1, round(step/dt)):numel(t);
ts = t(idx);
ys = ys_full(idx);
end
