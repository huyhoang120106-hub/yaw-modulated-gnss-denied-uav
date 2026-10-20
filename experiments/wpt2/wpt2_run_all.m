function [R, txt] = wpt2_run_all(stage)
%WPT2_RUN_ALL WP-T2 end to end (criterion: analysis/decision_criterion_wpt2.md).
%   [R, txt] = WPT2_RUN_ALL() runs every job of WPT2_JOBS (WPT2_RUN; resumes),
%   summarizes (WPT2_SUMMARY) into results/wpt2_summary.md and .mat, and draws
%   results/fig_wpt2_tsafe.png (FIG_WPT_TSAFE). WPT2_RUN_ALL('summary') only
%   summarizes. WPT2_RUN_ALL('partial') summarizes whatever jobs are complete
%   (Parts 2 and 3 once the sigma_u 1.5 jobs are done) into results/wpt2_partial.md,
%   without the figure. Part files of parallel workers (WPT2_RUN(job, part, nparts)) are
%   merged first when a job file is missing. The development seeds 10001-10050 come
%   from the WP-T runs (results/wpt_<cell>_dev.mat, results/wpc2_H1.mat).
root = add_project_paths();
for d = {'wpr', 'wpc', 'wpc2', 'wpc3', 'wpt', 'wpt2'}
    addpath(fullfile(root, 'experiments', d{1}));
end
addpath(fullfile(root, 'figures'));
p = params_default();
w = wpr_params(p);
t2 = wpt2_params(p, w);
if nargin < 1
    stage = 'all';
end
partial = strcmp(stage, 'partial');
if ~any(strcmp(stage, {'summary', 'partial'}))
    jobs = wpt2_jobs(t2);
    for j = 1:numel(jobs)
        wpt2_run(jobs(j));
    end
end
c = t2.t.cells;
nc = numel(c);
[dev, fresh, fixed] = deal(cell(1, nc));
rf = @(f) fullfile(root, 'results', f);
for i = 1:nc
    if partial && ~job_done(rf(sprintf('wpt2_%s_dev.mat', c(i).name)), numel(t2.dev_new))
        continue;
    end
    if strcmp(c(i).level, t2.t.ref_level) && abs(c(i).sigma - t2.t.ref_sigma) < 1e-12
        old = load(rf(t2.t.ref_dev_file));
    else
        old = load(rf(sprintf('wpt_%s_dev.mat', c(i).name)));
    end
    a = slim(old.res.runs);
    new = job_file(~partial, rf(sprintf('wpt2_%s_dev.mat', c(i).name)));
    b = slim(new.runs);
    dev{i} = slim([a.runs, b.runs]);
    if ~partial || job_done(rf(sprintf('wpt2_%s_fresh.mat', c(i).name)), numel(t2.fresh_seeds))
        fr = job_file(~partial, rf(sprintf('wpt2_%s_fresh.mat', c(i).name)));
        fresh{i} = slim(fr.runs);
    end
    if any(strcmp(c(i).level, t2.yaw_levels)) && abs(c(i).sigma - t2.yaw_sigma) < 1e-12
        fx = job_file(~partial, rf(sprintf('wpt2_%s_fixed.mat', c(i).name)));
        fixed{i} = slim(fx.runs);
    end
    if ~isequal(sort([dev{i}.runs.seed]), t2.dev_seeds)
        error('wpt2_run_all:dev', 'Cell %s: development seeds incomplete.', c(i).name);
    end
end
if partial
    [R, txt] = wpt2_summary(t2, dev, fresh, fixed, rf('wpt2_partial.md'));
    fprintf('%s\n', txt);
    return;
end
[R, txt] = wpt2_summary(t2, dev, fresh, fixed, rf('wpt2_summary.md'));
T = R.T;
for i = 1:numel(T)                  % function handles (k(t)) cannot be saved to a MAT file
    T(i).S = rmfield(T(i).S, 'kfun');
end
R.T = T;
cells = c; %#ok<NASGU>
save(rf('wpt2_summary.mat'), 'R', 'T', 'cells', '-v7');
fig_wpt_tsafe(rf('wpt2_summary.mat'), rf('fig_wpt2_tsafe.png'));
fprintf('%s\n', txt);
end

function ok = job_done(f, n)
% True when a job's runs (merged file or part files) hold n seeds.
if exist(f, 'file')
    L = load(f);
    ok = numel(L.res.runs) >= n;
    return;
end
parts = dir(strrep(f, '.mat', '_part*.mat'));
m = 0;
for k = 1:numel(parts)
    L = load(fullfile(fileparts(f), parts(k).name));
    m = m + numel(L.res.runs);
end
ok = m >= n;
end

function res = job_file(keep, f)
% A job's results, merging its part files first if needed (saved to f only when
% keep is true, so a partial summary never leaves a merged file behind).
if ~exist(f, 'file')
    parts = dir(strrep(f, '.mat', '_part*.mat'));
    if isempty(parts)
        error('wpt2_run_all:missing', 'No results for %s.', f);
    end
    files = fullfile(fileparts(f), {parts.name});
    if keep
        res = wpr_merge(files, f);
    else
        res = wpr_merge(files);
    end
    return;
end
L = load(f);
res = L.res;
end

function res = slim(runs)
% Only the fields the summary reads, so runs from different jobs concatenate.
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
