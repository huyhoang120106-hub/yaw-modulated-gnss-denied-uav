function V = cf_variants(g)
%CF_VARIANTS Stage CF (analysis/staged/env/CF_criteria.md): the calibration variants, as E1G_PARAMS settings g.
%   V0 as flown; V1 three drag starts; V2 least-squares claim floor; V3 profile likelihood; V4 = V1 + V2;
%   V5 = V1 + V3; V0it100 (logged only): V0 with 100 solver iterations; V6 one wind for the window with the
%   autocorrelation-corrected Fisher claim; V7 one wind, claim as V0.
st = [0.5 1 2];                                             % [-] NUMERIC: drag start multipliers (CF_criteria.md)
pg = [0.4 0.5 0.6 0.7 0.8 0.9 1 1.1 1.25 1.4 1.6 2 2.5];    % [-] NUMERIC: profile grid (CF_criteria.md)
it = 100;                                                   % [-] NUMERIC: the logged convergence check
wb = 1e4;                                                   % [s] NUMERIC: a wind block longer than any window (one wind)
V.V0 = g;
V.V1 = g; V.V1.sm_starts = st;
V.V2 = g; V.V2.sm_sig_ls = true;
V.V3 = g; V.V3.sm_prof = pg;
V.V4 = V.V1; V.V4.sm_sig_ls = true;
V.V5 = V.V1; V.V5.sm_prof = pg;
V.V0it100 = g; V.V0it100.sm_iter = it;
% revision 3 (the user: one mean wind, gusts as noise, the usual practice): one wind block for the whole window
V.V6 = g; V.V6.sm_blk = wb; V.V6.sm_sig_ls = true; V.V6.sm_sig_ac = true;   % + the Fisher claim, autocorrelation-corrected
V.V7 = g; V.V7.sm_blk = wb;                                                % the wind alone (claim as before)
end
