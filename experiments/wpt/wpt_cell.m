function [p, w, c3] = wpt_cell(p, w, t, cell)
%WPT_CELL Settings of one WP-T cell (gust sigma_u x IMU level).
%   [p, w, c3] = WPT_CELL(p, w, t, cell), t = WPT_PARAMS(p, w), cell one element of
%   t.cells. Sets the truth gust std (the filter's follows it, P2D_EKF_MODEL), the
%   IMU level (WPT_LEVEL), skips the in-loop PCRB, and returns the WP-C3 settings
%   with the A1 noise of this level (WPC2_PARAMS) and the WP-T fresh seeds.
p.wind.sigma_u = cell.sigma;
p.proto2d.gust.sigma = cell.sigma;
[p, w] = wpt_level(p, w, t.s, cell.level);
w.no_pcrb = true;
c3 = t.c3;
c3.c2 = wpc2_params(p, w);
c3.dev_seeds = t.dev_seeds;
c3.fresh_seeds = t.fresh_seeds;
end
