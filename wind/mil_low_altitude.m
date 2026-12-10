function [L_u, r_w] = mil_low_altitude(h, mil)
%MIL_LOW_ALTITUDE MIL-F-8785C low-altitude Dryden scale length and vertical intensity ratio.
%   [L_u, r_w] = MIL_LOW_ALTITUDE(h, mil): altitude h [m], mil = p.wind.mil (formula
%   constants, h in ft). L_u = L_v [m] = h/(a + b h)^e_L and r_w = sigma_w/sigma_u =
%   (a + b h)^e_s, both evaluated with h in feet (116.1 m and 0.556 at 20 m).
h_ft = h/mil.ft;
c = mil.a + mil.b*h_ft;
L_u = mil.ft*h_ft/c^mil.e_L;
r_w = c^mil.e_s;
end
