function res = wpt2_run(job, part, nparts)
%WPT2_RUN One WP-T2 job: runs of one cell and seed set, split over parallel workers.
%   res = WPT2_RUN(job, part, nparts), job = struct with fields cell (index into
%   WPT_PARAMS cells), set ('dev', 'fresh' or 'fixed'); part, nparts (default 1, 1)
%   take seeds(part:nparts:end). 'dev' = the new development seeds 10051-10300 in
%   scenario H1, 'fresh' = 50001-50200 in H1, 'fixed' = the yaw seeds in scenario F.
%   Estimators: A1 (and the diagnosis variants for the G1 / G2 cells at sigma_u 1.5
%   in 'dev' and 'fixed'). Writes results/wpt2_<cell>_<set>[_part<i>].mat; resumes.
if nargin < 2
    part = 1;
    nparts = 1;
end
root = add_project_paths();
for d = {'wpr', 'wpc', 'wpc2', 'wpc3', 'wpt', 'wpt2'}
    addpath(fullfile(root, 'experiments', d{1}));
end
p0 = params_default();
w0 = wpr_params(p0);
t2 = wpt2_params(p0, w0);
cell = t2.t.cells(job.cell);
[p, w, c3] = wpt_cell(p0, w0, t2.t, cell);
names = {'A1'};
diag_cell = any(strcmp(cell.level, t2.diag_levels)) && abs(cell.sigma - t2.yaw_sigma) < 1e-12;
scenario = 'H1';
switch job.set
    case 'dev'
        seeds = t2.dev_new;
    case 'fresh'
        seeds = t2.fresh_seeds;
        diag_cell = false;
    case 'fixed'
        seeds = t2.yaw_seeds;
        scenario = t2.fixed;
    otherwise
        error('wpt2_run:set', 'Unknown set ''%s''.', job.set);
end
if diag_cell
    names = t2.diag_names;
end
seeds = seeds(part:nparts:end);
f = sprintf('wpt2_%s_%s', cell.name, job.set);
if nparts > 1
    f = sprintf('%s_part%d', f, part);
end
res = wpc2_monte_carlo(p, w, c3.c2, scenario, names, seeds, fullfile(root, 'results', [f '.mat']), false);
end
