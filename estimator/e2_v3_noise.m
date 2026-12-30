function rw = e2_v3_noise(tt, sig_h, ratio)
%E2_V3_NOISE E2 v3 (L28 fix): the known variance of the vertical wind that the sensor-only fixed point (E3_VBZ_FIXED) leaks into one E2
%   sample. The fixed point takes the vertical wind as 0; the true one, of Dryden intensity sigma_wz = ratio sigma_h, enters the
%   horizontal wind estimate through the tilt of the body z axis: per sample, summed over the two horizontal axes,
%       r_w = (R_hat(1,3)^2 + R_hat(2,3)^2) sigma_wz^2.
%   rw = E2_V3_NOISE(tt, sig_h, ratio): tt (1 x n) the sampled tilt factors R_hat(1,3)^2 + R_hat(2,3)^2 (E.e2_tt), sig_h [m/s] the horizontal
%   gust intensity (current identified law, or the build value before the first law), ratio = sigma_w / sigma_u of the MIL-F-8785C
%   low-altitude Dryden model at the flight altitude (g.v3_wratio, wind/mil_low_altitude.m). The estimator's own model values only.
rw = tt.*(ratio*sig_h)^2;
end
