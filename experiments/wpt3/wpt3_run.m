function res = wpt3_run(job, part, nparts)
%WPT3_RUN One WP-T3 job, split over parallel workers.
%   res = WPT3_RUN(job, part, nparts), job = struct with fields cell (index into the
%   WP-T cells), set and est: set 'p1' runs the Part 1 seeds with {'A1', 'A1h'};
%   'dev' the development seeds 10001-10300 not yet run with est; 'fresh' the WP-T3
%   fresh seeds; est is the Part 2 estimator name ('A1h' or 'A1'). Scenario H1.
%   Writes results/wpt3_<cell>_<set>[_part<i>].mat; resumes.
if nargin < 2
    part = 1;
    nparts = 1;
end
root = add_project_paths();
for d = {'wpr', 'wpc', 'wpc2', 'wpc3', 'wpt', 'wpt2', 'wpt3'}
    addpath(fullfile(root, 'experiments', d{1}));
end
p0 = params_default();
w0 = wpr_params(p0);
t3 = wpt3_params(p0, w0);
cell = t3.t2.t.cells(job.cell);
[p, w, c3] = wpt_cell(p0, w0, t3.t2.t, cell);
switch job.set
    case 'p1'
        seeds = t3.p1_seeds;
        names = t3.p1_names;
    case 'dev'
        seeds = t3.dev_seeds;
        if any(strcmp(cell.level, t3.p1_run_levels)) && abs(cell.sigma - t3.p1_sigma) < 1e-12
            seeds = setdiff(seeds, t3.p1_seeds);
        end
        names = {job.est};
    case 'fresh'
        seeds = t3.fresh_seeds;
        names = {job.est};
    otherwise
        error('wpt3_run:set', 'Unknown set ''%s''.', job.set);
end
seeds = seeds(part:nparts:end);
f = sprintf('wpt3_%s_%s', cell.name, job.set);
if nparts > 1
    f = sprintf('%s_part%d', f, part);
end
res = wpc2_monte_carlo(p, w, c3.c2, 'H1', names, seeds, fullfile(root, 'results', [f '.mat']), false);
end
