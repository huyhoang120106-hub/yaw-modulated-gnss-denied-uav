function xdot = tws_f(x, u, mdl)
%TWS_F State derivative of the tilt-wind separation model (double or sym).
%   xdot = TWS_F(x, u, mdl): x = [x19; wd] (22) or x19 (19). The first 19
%   states follow OBS_F; with wd the wind drifts, w' = wd, wd' = 0.
xdot = obs_f(x(1:19), u, mdl);
if numel(x) > 19
    xdot(17:19) = x(20:22);
    xdot = [xdot; zeros(3, 1)];
end
end
