function [S, res] = wpr_run_all(in_file)
%WPR_RUN_ALL WP-R: Monte Carlo on the 50 development seeds, then the decision tables.
%   [S, res] = WPR_RUN_ALL() runs WPR_MONTE_CARLO into results/wpr.mat (resumes if
%   present) and writes results/wpr_summary.md (WPR_SUMMARY).
%   [S, res] = WPR_RUN_ALL(in_file) only summarizes an existing file.
%   To split over processes: WPR_MONTE_CARLO(p, w, w.seeds(i:4:end), part_i)
%   for i = 1..4, then WPR_MERGE({parts}, 'results/wpr.mat') and WPR_RUN_ALL('results/wpr.mat').
root = add_project_paths();
addpath(fullfile(root, 'experiments', 'wpr'));
p = params_default();
w = wpr_params(p);
if nargin < 1 || isempty(in_file)
    in_file = fullfile(root, 'results', 'wpr.mat');
    res = wpr_monte_carlo(p, w, w.seeds, in_file);
else
    L = load(in_file);
    res = L.res;
end
[S, txt] = wpr_summary(res, fullfile(root, 'results', 'wpr_summary.md'));
fprintf('%s\n', txt);
end
