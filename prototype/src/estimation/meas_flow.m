function [h, H] = meas_flow(x)
%MEAS_FLOW Optical flow + rangefinder: horizontal ground velocity in the body frame.
%   h = S*R'*v, S = [I2 0].
ix = eskf_index();
u = x.R'*x.v;
h = u(1:2);
H = zeros(2, ix.n);
Rt = x.R';
H(:, ix.v) = Rt(1:2, :);
Su = skew(u);
H(:, ix.th) = Su(1:2, :);
end
