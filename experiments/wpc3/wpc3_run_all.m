function [S, fresh] = wpc3_run_all(stage)
%WPC3_RUN_ALL WP-C3 end to end (criterion: analysis/decision_criterion_wpc3.md).
%   [S, fresh] = WPC3_RUN_ALL() runs H1 (WPC2_MONTE_CARLO, scenario 'H1', A1) on
%   the 200 fresh seeds into results/wpc3_fresh.mat (resumes), calibrates k(t) on
%   results/wpc2_H1.mat (development seeds, WPC2_RUN_ALL) and writes
%   results/wpc3_summary.md. WPC3_RUN_ALL('summary') only summarizes.
root = add_project_paths();
for d = {'wpr', 'wpc', 'wpc2', 'wpc3'}
    addpath(fullfile(root, 'experiments', d{1}));
end
p = params_default();
w = wpr_params(p);
c3 = wpc3_params(p, w);
ff = fullfile(root, 'results', 'wpc3_fresh.mat');
if nargin < 1 || ~strcmp(stage, 'summary')
    fresh = wpc2_monte_carlo(p, w, c3.c2, 'H1', {'A1'}, c3.fresh_seeds, ff, false);
else
    L = load(ff);
    fresh = L.res;
end
D = load(fullfile(root, 'results', 'wpc2_H1.mat'));
[S, txt] = wpc3_summary(D.res, fresh, c3, fullfile(root, 'results', 'wpc3_summary.md'));
fprintf('%s\n', txt);
end
