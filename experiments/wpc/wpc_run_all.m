function [S, res] = wpc_run_all(in_file)
%WPC_RUN_ALL WP-C: Monte Carlo on the 50 seeds, then the tables (needs results/wpg.mat).
%   [S, res] = WPC_RUN_ALL() runs WPC_MONTE_CARLO into results/wpc.mat (resumes if
%   present) and writes results/wpc_summary.md with E0, E4, G1, G3 from
%   results/wpg.mat (WPG_RUN_ALL). WPC_RUN_ALL(in_file) only summarizes. To split
%   over processes: WPC_MONTE_CARLO(p, w, c, c.seeds(i:4:end), part_i), then
%   WPR_MERGE({parts}, 'results/wpc.mat') and WPC_RUN_ALL('results/wpc.mat').
root = add_project_paths();
addpath(fullfile(root, 'experiments', 'wpr'));
addpath(fullfile(root, 'experiments', 'wpg'));
addpath(fullfile(root, 'experiments', 'wpc'));
p = params_default();
w = wpr_params(p);
c = wpc_params(p, w);
if nargin < 1 || isempty(in_file)
    in_file = fullfile(root, 'results', 'wpc.mat');
    res = wpc_monte_carlo(p, w, c, c.seeds, in_file);
else
    L = load(in_file);
    res = L.res;
end
G = load(fullfile(root, 'results', 'wpg.mat'));
[S, txt] = wpc_summary(res, G.res, fullfile(root, 'results', 'wpc_summary.md'));
fprintf('%s\n', txt);
end
