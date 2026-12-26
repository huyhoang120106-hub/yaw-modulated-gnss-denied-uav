function e1_diag(part, nparts)
%E1_DIAG E1 diagnosis (analysis/staged/err/E1.md): the R0 cell s 5 m/s, sigma 0, dT 2 (cal on,
%   CB quadratic truth, drag_u drawn per seed as in R0) run through the E1 synthetic-wind path
%   (opt.wind_spec, steady), seeds 92101-92108, policies fixed / sA. If the E1 path is right,
%   L* matches the R0 files r0_s5_g00_T2_{fixed,sweep}_<seed>.mat. Writes
%   results/err/e1diag_<policy>_<seed>.mat.
seeds = 92101:92108;
c = struct('speed', 5, 'sigma', 0, 'model', 'dryden', 'form', 'steady', 'dT', 2, 'drag_u', NaN, ...
    'share', 0, 'cal', true, 'L_scale', 1, 'ramp', [], 'ramp_dw', [], 'dgust', [], 'u', []);
D = repmat(c, 1, numel(seeds));
for i = 1:numel(seeds)
    D(i).seed = seeds(i);
end
e1_run(part, nparts, 'diag', D);
end
