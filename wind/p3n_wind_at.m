function w = p3n_wind_at(W, t)
%P3N_WIND_AT Segment wind at times t [s] by the 2D rule: linear between samples (stage S5, item W).
%   w = P3N_WIND_AT(W, t): W from P3N_WIND_SEG, t a vector of times from the segment start; w is 3 x numel(t) [m/s]
%   toward N, E, D. Rows 1-2 are the horizontal wind (WPN_SIMULATE:992-995: tt = t fs, i0 = floor(tt),
%   fr = tt - i0, w = wd(:, i0+1)(1-fr) + wd(:, i0+2) fr). Row 3 is the measured vertical by the same rule, or 0
%   for a 'dryden' segment (the caller adds the Dryden vertical). Errors p3n_wind_at:range outside the segment.
t = t(:).';
tt = t*W.fs;
i0 = floor(tt);
fr = tt - i0;
n = size(W.wh, 2);
assert(all(i0 >= 0) && all(i0 + 2 <= n), 'p3n_wind_at:range', 'time outside the segment (0 .. %g s)', (n - 2)/W.fs);
w = zeros(3, numel(t));
w(1:2, :) = W.wh(:, i0 + 1).*(1 - fr) + W.wh(:, i0 + 2).*fr;
if ~isempty(W.wz)
    w(3, :) = W.wz(i0 + 1).*(1 - fr) + W.wz(i0 + 2).*fr;
end
end
