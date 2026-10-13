function [W, wind] = dryden_step(W)
%DRYDEN_STEP Advance the Dryden filters one step and return the world-frame wind.
%   [W, wind] = DRYDEN_STEP(W) returns wind = mean wind + gusts [m/s] (3x1).
if ~W.enabled
    wind = W.mean;
    return;
end
g = zeros(3, 1);
for i = 1:3
    f = W.axis{i};
    g(i) = f.C*f.x;
    f.x = f.Ad*f.x + f.Lq*randn(size(f.x));
    W.axis{i} = f;
end
wind = W.mean + W.R_wind*g;
end
