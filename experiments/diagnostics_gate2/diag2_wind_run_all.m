function s = diag2_wind_run_all(in_file)
%DIAG2_WIND_RUN_ALL Wind non-stationarity sweep: Monte Carlo, summary and regime map.
%   s = DIAG2_WIND_RUN_ALL() runs DIAG2_WIND_SWEEP on all cells (N = 50
%   development seeds, D2 setup), writes results/diag2_wind.mat,
%   results/diag2_wind_summary.md and results/diag2_wind_regime.png.
%   s = DIAG2_WIND_RUN_ALL(in_file) only summarises an existing results file.
%   Logged only: no gate decision, Gate 2 unchanged. Run from the repository root:
%     addpath('checks'); root = add_project_paths;
%     addpath(fullfile(root, 'experiments', 'diagnostics_gate2')); diag2_wind_run_all
%   To split the work over processes: diag2_wind_sweep(p, d, cells, file) on
%   disjoint cell sets, then diag2_wind_merge({files}, 'results/diag2_wind.mat').
root = add_project_paths();
out_file = fullfile(root, 'results', 'diag2_wind.mat');
if nargin < 1 || isempty(in_file)
    p = params_default();
    d = diag2_params(p);
    diag2_wind_sweep(p, d, [], out_file);
    in_file = out_file;
end
S = load(in_file);
s = diag2_wind_summary(S.res, fullfile(root, 'results', 'diag2_wind_summary.md'));
diag2_wind_figure(in_file, fullfile(root, 'results', 'diag2_wind_regime.png'));
end
