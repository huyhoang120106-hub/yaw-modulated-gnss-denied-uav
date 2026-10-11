function [h, H] = meas_alt(x)
%MEAS_ALT Rangefinder/barometer altitude.
ix = eskf_index();
h = x.p(3);
H = zeros(1, ix.n);
H(1, ix.p(3)) = 1;
end
