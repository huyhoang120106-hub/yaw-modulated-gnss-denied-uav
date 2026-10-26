function [p, w, qc] = wps_cell(p, w, s, level, sigma)
%WPS_CELL Settings of one WP-S configuration (IMU level, gust sigma_u), as WPT_CELL.
%   [p, w, qc] = WPS_CELL(p, w, s, level, sigma), s = WPS_PARAMS: truth and filter
%   gust std sigma, the IMU level (WPT_LEVEL), and the A1 tilt noise qc of the
%   level (WPC2_PARAMS c.qc).
p.wind.sigma_u = sigma;
p.proto2d.gust.sigma = sigma;
[p, w] = wpt_level(p, w, s.t.s, level);
w.no_pcrb = true;
c2 = wpc2_params(p, w);
qc = c2.c.qc;
end
