function V = cf_variants(g)
%CF_VARIANTS Stage CF (analysis/staged/env/CF_criteria.md): the calibration variants, as E1G_PARAMS settings g.
%   V0 as flown; V1 three drag starts; V2 least-squares claim floor; V3 profile likelihood; V4 = V1 + V2;
%   V5 = V1 + V3; V0it100 (logged only): V0 with 100 solver iterations.
st = [0.5 1 2];                                             % [-] NUMERIC: drag start multipliers (CF_criteria.md)
pg = [0.4 0.5 0.6 0.7 0.8 0.9 1 1.1 1.25 1.4 1.6 2 2.5];    % [-] NUMERIC: profile grid (CF_criteria.md)
it = 100;                                                   % [-] NUMERIC: the logged convergence check
V.V0 = g;
V.V1 = g; V.V1.sm_starts = st;
V.V2 = g; V.V2.sm_sig_ls = true;
V.V3 = g; V.V3.sm_prof = pg;
V.V4 = V.V1; V.V4.sm_sig_ls = true;
V.V5 = V.V1; V.V5.sm_prof = pg;
V.V0it100 = g; V.V0it100.sm_iter = it;
end
