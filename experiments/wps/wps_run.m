function res = wps_run(job, part, nparts, out_dir)
%WPS_RUN One WP-S job (WPS_JOBS), split over parallel workers.
%   res = WPS_RUN(job, part, nparts, out_dir) runs WPS_SIMULATE for the seeds
%   job.seeds(part:nparts:end) and writes <out_dir>/wps_<stage>_<cell>_<set>
%   [_part<i>].mat (default out_dir: results/) after every seed; a call with the
%   same file resumes. res.job, res.runs (WPS_SIMULATE outputs, CLAUDE.md rule 7).
if nargin < 2
    part = 1;
    nparts = 1;
end
root = add_project_paths();
for d = {'wpr', 'wpc', 'wpc2', 'wpc3', 'wpt', 'wpt2', 'wpt3', 'wps'}
    addpath(fullfile(root, 'experiments', d{1}));
end
if nargin < 4 || isempty(out_dir)
    out_dir = fullfile(root, 'results');
end
p0 = params_default();
w0 = wpr_params(p0);
s = wps_params(p0, w0);
[p, w, qc] = wps_cell(p0, w0, s, job.level, job.sigma);
pols = wps_policies(s, job.pols);
ests = wps_ests(job.ests, qc);
seeds = job.seeds(part:nparts:end);
f = sprintf('wps_%s_%s_%s', job.stage, job.cell, job.set);
if nparts > 1
    f = sprintf('%s_part%d', f, part);
end
f = fullfile(out_dir, [f '.mat']);
res.job = job;
res.runs = struct([]);
if exist(f, 'file')
    L = load(f);
    res = L.res;
    fprintf('Resuming %s: %d seeds done.\n', f, numel(res.runs));
end
for sd = seeds(:).'
    if ~isempty(res.runs) && any([res.runs.seed] == sd)
        continue;
    end
    t0 = tic;
    opt = struct('delta', job.delta);
    if isfield(job, 'trunk')
        opt.trunk = job.trunk;
    end
    out = wps_simulate(p, w, s, sd, pols, ests, opt);
    out.wall = toc(t0);
    if isempty(res.runs)
        res.runs = out;
    else
        res.runs(end + 1) = out;
    end
    fprintf('%s %s %s seed %d (t_loss %.1f s): %.0f s\n', job.stage, job.cell, job.set, sd, out.t_loss, out.wall);
    save(f, 'res', '-v7');
end
end
