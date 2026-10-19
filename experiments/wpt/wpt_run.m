function res = wpt_run(i_cell, set, part, nparts)
%WPT_RUN Runs of one WP-T cell: H1 (A1) and E0 on the development or fresh seeds.
%   res = WPT_RUN(i_cell, set, part, nparts), set 'dev' or 'fresh'; part, nparts
%   (default 1, 1) split the seeds as seeds(part:nparts:end) for parallel workers.
%   Writes results/wpt_<cell>_<set>.mat (or _part<i>.mat); resumes. The reference
%   cell (G1, sigma_u 1.5) reuses results/wpc2_H1.mat for 'dev' (WPT_RUN_ALL).
if nargin < 3
    part = 1;
    nparts = 1;
end
root = add_project_paths();
for d = {'wpr', 'wpc', 'wpc2', 'wpc3', 'wpt'}
    addpath(fullfile(root, 'experiments', d{1}));
end
p0 = params_default();
w0 = wpr_params(p0);
t = wpt_params(p0, w0);
cell = t.cells(i_cell);
[p, w, c3] = wpt_cell(p0, w0, t, cell);
if strcmp(set, 'dev')
    seeds = c3.dev_seeds;
else
    seeds = c3.fresh_seeds;
end
seeds = seeds(part:nparts:end);
f = sprintf('wpt_%s_%s', cell.name, set);
if nparts > 1
    f = sprintf('%s_part%d', f, part);
end
res = wpc2_monte_carlo(p, w, c3.c2, 'H1', {'A1'}, seeds, fullfile(root, 'results', [f '.mat']), false);
end
