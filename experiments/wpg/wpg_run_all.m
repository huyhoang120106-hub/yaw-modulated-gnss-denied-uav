function [S, res] = wpg_run_all(in_file)
%WPG_RUN_ALL WP-G: Monte Carlo on the 50 WP-R seeds, then the decision table.
%   [S, res] = WPG_RUN_ALL() runs WPG_MONTE_CARLO into results/wpg.mat (resumes
%   if present) and writes results/wpg_summary.md. WPG_RUN_ALL(in_file) only
%   summarizes an existing file. To split over processes:
%   WPG_MONTE_CARLO(p, w, g, g.seeds(i:4:end), part_i), then
%   WPR_MERGE({parts}, 'results/wpg.mat') and WPG_RUN_ALL('results/wpg.mat').
root = add_project_paths();
addpath(fullfile(root, 'experiments', 'wpr'));
addpath(fullfile(root, 'experiments', 'wpg'));
p = params_default();
w = wpr_params(p);
g = wpg_params(p, w);
if nargin < 1 || isempty(in_file)
    in_file = fullfile(root, 'results', 'wpg.mat');
    res = wpg_monte_carlo(p, w, g, g.seeds, in_file);
else
    L = load(in_file);
    res = L.res;
end
[S, txt] = wpg_summary(res, fullfile(root, 'results', 'wpg_summary.md'));
fprintf('%s\n', txt);
end
