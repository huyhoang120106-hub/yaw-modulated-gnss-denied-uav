function [R, txt] = wpt3_run_all(stage, est)
%WPT3_RUN_ALL WP-T3 summaries (criterion: analysis/decision_criterion_wpt3.md).
%   [R, txt] = WPT3_RUN_ALL('p1') summarizes Part 1 (A1h against E0 and A1; G0 from
%   the WP-T2 runs, where A1h = A1 = E0) and returns R.wins and the Part 2 estimator
%   R.est. WPT3_RUN_ALL('summary', est) adds Part 2 for est ('A1h' or 'A1'), writes
%   results/wpt3_summary.md and .mat and draws results/fig_wpt3_tsafe.png.
%   The runs themselves are made by WPT3_RUN over WPT3_JOBS (parallel workers);
%   part files are merged here first when a job file is missing.
root = add_project_paths();
for d = {'wpr', 'wpc', 'wpc2', 'wpc3', 'wpt', 'wpt2', 'wpt3'}
    addpath(fullfile(root, 'experiments', d{1}));
end
addpath(fullfile(root, 'figures'));
p = params_default();
w = wpr_params(p);
t3 = wpt3_params(p, w);
rf = @(f) fullfile(root, 'results', f);
c = t3.t2.t.cells;
% Part 1
p1 = cell(1, numel(t3.p1_levels));
for l = 1:numel(t3.p1_levels)
    i = find(strcmp({c.level}, t3.p1_levels{l}) & abs([c.sigma] - t3.p1_sigma) < 1e-12);
    if any(strcmp(t3.p1_levels{l}, t3.p1_run_levels))
        r = job_file(rf(sprintf('wpt3_%s_p1.mat', c(i).name)));
    else
        r = job_file(rf(sprintf('wpt2_%s_dev.mat', c(i).name)));
        r.runs = alias(r.runs);         % G0: A1h = A1 (q_c = 0)
    end
    p1{l} = pick(slim(r.runs), t3.p1_seeds);
end
if nargin < 2
    est = '';
end
nc = numel(c);
[dev, fresh] = deal(cell(1, nc));
if strcmp(stage, 'summary')
    for i = 1:nc
        dev{i} = dev_runs(t3, c(i), est, rf);
        fr = job_file(rf(sprintf('wpt3_%s_fresh.mat', c(i).name)));
        fresh{i} = slim(fr.runs);
    end
end
[R, txt] = wpt3_summary(t3, p1, est, dev, fresh);
if isempty(est)
    R.est = 'A1';
    if R.wins
        R.est = 'A1h';
    end
end
if strcmp(stage, 'summary')
    md = rf('wpt3_summary.md');
    fid = fopen(md, 'w');
    fprintf(fid, '%s\n', txt);
    fclose(fid);
    T = R.T;
    for i = 1:numel(T)              % function handles (k(t)) cannot be saved to a MAT file
        T(i).S = rmfield(T(i).S, 'kfun');
    end
    R.T = T;
    cells = c; %#ok<NASGU>
    save(rf('wpt3_summary.mat'), 'R', 'T', 'cells', '-v7');
    fig_wpt_tsafe(rf('wpt3_summary.mat'), rf('fig_wpt3_tsafe.png'));
end
fprintf('%s\n', txt);
end

function res = dev_runs(t3, cl, est, rf)
% The 300 development runs of one cell with est.(est) and est.E0.
G0 = strcmp(cl.level, 'G0');
if strcmp(est, 'A1') || G0
    if strcmp(cl.level, t3.t2.t.ref_level) && abs(cl.sigma - t3.t2.t.ref_sigma) < 1e-12
        old = load(rf(t3.t2.t.ref_dev_file));
    else
        old = load(rf(sprintf('wpt_%s_dev.mat', cl.name)));
    end
    new = job_file(rf(sprintf('wpt2_%s_dev.mat', cl.name)));
    a = slim(alias(old.res.runs));
    b = slim(alias(new.runs));
    runs = [a.runs, b.runs];
else
    new = job_file(rf(sprintf('wpt3_%s_dev.mat', cl.name)));
    b = slim(new.runs);
    runs = b.runs;
    if any(strcmp(cl.level, t3.p1_run_levels)) && abs(cl.sigma - t3.p1_sigma) < 1e-12
        q = job_file(rf(sprintf('wpt3_%s_p1.mat', cl.name)));
        a = slim(q.runs);
        runs = [runs, a.runs];
    end
end
res = slim(runs);
if ~isequal([res.runs.seed], t3.dev_seeds)
    error('wpt3_run_all:dev', 'Cell %s: development seeds incomplete.', cl.name);
end
end

function runs = alias(runs)
% A1h = A1 where the tilt noise is zero (G0) or for the A1 estimator path.
for s = 1:numel(runs)
    if ~isfield(runs(s).est, 'A1h')
        runs(s).est.A1h = runs(s).est.A1;
    end
end
end

function res = pick(res, seeds)
[ok, j] = ismember(seeds, [res.runs.seed]);
if ~all(ok)
    error('wpt3_run_all:seeds', 'Missing seeds, e.g. %d.', seeds(find(~ok, 1)));
end
res.runs = res.runs(j);
end

function res = job_file(f)
% A job's results, merging its part files in memory if the job file is missing.
if exist(f, 'file')
    L = load(f);
    res = L.res;
    return;
end
parts = dir(strrep(f, '.mat', '_part*.mat'));
if isempty(parts)
    error('wpt3_run_all:missing', 'No results for %s.', f);
end
res = wpr_merge(fullfile(fileparts(f), {parts.name}));
end

function res = slim(runs)
% Only the fields the summaries read, sorted by seed, so runs of different jobs concatenate.
out = struct('seed', {}, 't', {}, 't_loss', {}, 'x_true', {}, 'est', {});
for s = 1:numel(runs)
    e = struct();
    for nm = fieldnames(runs(s).est).'
        o = runs(s).est.(nm{1});
        e.(nm{1}) = struct('x_hat', o.x_hat, 'Ppp', o.Ppp);
    end
    out(s) = struct('seed', runs(s).seed, 't', runs(s).t, 't_loss', runs(s).t_loss, 'x_true', runs(s).x_true, 'est', e);
end
[~, o] = sort([out.seed]);
res.runs = out(o);
end
