function p3 = p3_wind_case(p3, idx)
%P3_WIND_CASE Wind settings of P3_PARAMS for one point of the wind ranges.
%   p3 = P3_WIND_CASE(p3, idx), idx = indices into [speed, direction, sigma_u,
%   altitude, V_min] ranges. Sets p3.wind.mean (NED), the MIL-F-8785C low-altitude
%   Dryden parameters (sigma_v = sigma_u, sigma_w = sigma_u (0.177 + 0.000823 h)^0.4,
%   L_u = L_v = h/(0.177 + 0.000823 h)^1.2 with h in ft (MIL_LOW_ALTITUDE, constants
%   p3.wind.mil), L_w = h) and V_min. Erratum 2026-10-29: h was used in metres.
w = p3.wind;
spd = w.speed_range(idx(1));
dir = w.dir_range(idx(2));
w.mean = spd*[cos(dir); sin(dir); 0];
w.sigma_u = w.sigma_u_range(idx(3));
h = w.altitude_range(idx(4));
w.altitude = h;
w.sigma_v = w.sigma_u;
[w.L_u, r_w] = mil_low_altitude(h, w.mil);
w.sigma_w = w.sigma_u*r_w;
w.L_v = w.L_u;
w.L_w = h;
w.V_min = w.V_min_range(idx(5));
p3.wind = w;
end
