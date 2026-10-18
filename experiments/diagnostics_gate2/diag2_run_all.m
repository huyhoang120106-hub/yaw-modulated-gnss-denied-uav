function s = diag2_run_all(in_file)
%DIAG2_RUN_ALL Gate 2 diagnostics: Monte Carlo, summary table and figures.
%   s = DIAG2_RUN_ALL() runs DIAG2_MONTE_CARLO on d.seeds (N = 50 development
%   seeds), writes results/diag2.mat, results/diag2_summary.md and the three
%   figures (DIAG2_FIGURES). s = DIAG2_RUN_ALL(in_file) only summarises an
%   existing results file. Logged only: no gate decision, Gate 2 unchanged.
%   Run from the repository root:
%     addpath('checks'); root = add_project_paths;
%     addpath(fullfile(root, 'experiments', 'diagnostics_gate2')); diag2_run_all
root = add_project_paths();
out_file = fullfile(root, 'results', 'diag2.mat');
if nargin < 1 || isempty(in_file)
    p = params_default();
    d = diag2_params(p);
    diag2_monte_carlo(p, d, d.seeds, out_file);
    in_file = out_file;
end
S = load(in_file);
s = diag2_summary(S.res, fullfile(root, 'results', 'diag2_summary.md'));
diag2_figures(in_file, fullfile(root, 'results'));
end
