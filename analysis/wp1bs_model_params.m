function m = wp1bs_model_params(p, b, pl)
%WP1BS_MODEL_PARAMS Constants of BND_F / BND_H for a WP1b-sourced platform.
%   m = WP1BS_MODEL_PARAMS(p, b, pl), pl one element of WP1BS_PARAMS(p).plat:
%   BND_MODEL_PARAMS with the mass and the drag (d0, D1, D2) of that platform.
%   The estimator drag-scale states k_d scale D1 and D2 (BND_F), so the WP1
%   +/-15 % drag mismatch applies to the linear drag of P2 and P3 as well.
m = bnd_model_params(p, b);
m.m = pl.m;
m.d0 = pl.d0(:);
m.D1 = pl.D1;
m.D2 = pl.D2;
end
