function [m, m0] = p3_mag(R, c, D, p3)
%P3_MAG Pixhawk 4 IST8310 magnetometer sample of a Phase 3D run [uT].
%   [m, m0] = P3_MAG(R, c, D, p3), R body -> NED, c the motor-current fraction
%   (mean of the P3_ROTOR fractions: SK8 current / current at 100% throttle, Iris
%   Om^2 / w_max^2), D = P3_DRAW_RUN:
%     m0 = (I + S_si) R' B + b_hi + k_mc c          (PLAN.md m = R'B + delta_m)
%     m  = m0 quantized to p3.mag.lsb (IST8310 0.3 uT/LSB) and clipped to its range.
m0 = R.'*p3.mag.B_ned;
m0 = m0 + D.S_si*m0 + D.b_hi + D.k_mc*c;
m = p3.mag.lsb*round(m0/p3.mag.lsb);
m = max(min(m, p3.mag.range), -p3.mag.range);
end
