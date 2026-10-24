function [R, txt] = wps_run_all(stage, partial)
%WPS_RUN_ALL WP-S summaries (criterion: analysis/decision_criterion_wps.md).
%   [R, txt] = WPS_RUN_ALL('A') summarizes Part A (results/wps_A_summary.md, .mat,
%   fig_wps_policies.png, fig_wps_since.png) and prints the chosen policies.
%   WPS_RUN_ALL('B') Part B (needs the Part A summary), WPS_RUN_ALL('C') Part C
%   (results/wps_C_summary.md, .mat, fig_wps_tsafe.png), WPS_RUN_ALL('D') Part D,
%   WPS_RUN_ALL('E') Part E (needs the Part A and Part C summaries).
%   The runs are made by WPS_RUN over WPS_JOBS (parallel workers); their part files
%   are merged here in memory. partial = true (default false) accepts incomplete
%   jobs (development checks only; the reported summaries need every seed).
if nargin < 2
    partial = false;
end
root = add_project_paths();
for d = {'wpr', 'wpc', 'wpc2', 'wpc3', 'wpt', 'wpt2', 'wpt3', 'wps'}
    addpath(fullfile(root, 'experiments', d{1}));
end
addpath(fullfile(root, 'figures'));
p = params_default();
w = wpr_params(p);
s = wps_params(p, w);
rf = @(f) fullfile(root, 'results', f);
switch stage
    case 'A'
        jobs = wps_jobs(s, 'A');
        runs = cell(1, numel(jobs));
        for i = 1:numel(jobs)
            runs{i} = job_runs(jobs(i), rf, partial);
        end
        seeds = intersect([runs{1}.seed], [runs{2}.seed]);
        runs = cellfun(@(r) r(ismember([r.seed], seeds)), runs, 'UniformOutput', false);
        [R, txt] = wps_summary_a(s, runs);
        save_txt(rf('wps_A_summary.md'), txt);
        save(rf('wps_A_summary.mat'), 'R', '-v7');
        fig_wps_policies(rf('wps_A_summary.mat'), rf('fig_wps_policies.png'));
        fig_wps_since(rf('wps_A_summary.mat'), rf('fig_wps_since.png'));
        fprintf('CHOSEN best=%s best_b=%s\n', R.best, R.best_b);
    case 'B'
        A = load(rf('wps_A_summary.mat'));
        jobs = wps_jobs(s, 'B', A.R);
        runs = cell(1, numel(jobs));
        labels = cell(1, numel(jobs));
        for i = 1:numel(jobs)
            runs{i} = job_runs(jobs(i), rf, partial);
            labels{i} = jobs(i).level;
        end
        [R, txt] = wps_summary_b(s, runs, labels);
        save_txt(rf('wps_B_summary.md'), txt);
        save(rf('wps_B_summary.mat'), 'R', '-v7');
    case 'C'
        A = load(rf('wps_A_summary.mat'));
        jobs = wps_jobs(s, 'C', A.R);
        nc = numel(s.t.cells);
        [dev, fresh] = deal(cell(1, nc));
        for i = 1:numel(jobs)
            c = find(strcmp({s.t.cells.name}, jobs(i).cell));
            r = job_runs(jobs(i), rf, partial);
            if strcmp(jobs(i).set, 'dev')
                dev{c} = r;
            else
                fresh{c} = r;
            end
        end
        for c = 1:nc
            if isempty(dev{c}) || isempty(fresh{c})
                [dev{c}, fresh{c}] = deal([]);
            end
        end
        [R, txt] = wps_summary_c(s, dev, fresh, A.R.best);
        T = R.T;
        for i = 1:numel(T)              % function handles (k(t)) cannot be saved to a MAT file
            T(i).S = rmfield(T(i).S, 'kfun');
        end
        R.T = T;
        cells = s.t.cells; %#ok<NASGU>
        save_txt(rf('wps_C_summary.md'), txt);
        save(rf('wps_C_summary.mat'), 'R', 'T', 'cells', '-v7');
        fig_wpt_tsafe(rf('wps_C_summary.mat'), rf('fig_wps_tsafe.png'), sprintf('%s (A1)', strrep(A.R.best, '_', ' ')));
    case 'E'
        A = load(rf('wps_A_summary.mat'));
        C = load(rf('wps_C_summary.mat'));
        jobs = wps_jobs(s, 'E', A.R);
        runs = cell(1, numel(jobs));
        kc = struct('knots', {}, 'k', {});
        for i = 1:numel(jobs)
            runs{i} = job_runs(jobs(i), rf, partial);
            S = C.T(strcmp({C.T.name}, jobs(i).cell)).S;
            kc(i) = struct('knots', S.knots, 'k', S.k);
        end
        [R, txt] = wps_summary_e(s, runs, kc);
        save_txt(rf('wps_E_summary.md'), txt);
        save(rf('wps_E_summary.mat'), 'R', '-v7');
    case 'D'
        A = load(rf('wps_A_summary.mat'));
        [R, txt] = wps_summary_d(s, A.R);
        save_txt(rf('wps_D_summary.md'), txt);
        save(rf('wps_D_summary.mat'), 'R', '-v7');
    otherwise
        error('wps_run_all:stage', 'Unknown stage ''%s''.', stage);
end
fprintf('%s\n', txt);
end

function runs = job_runs(job, rf, partial)
% The runs of one job, merged from its part files, sorted by seed.
f = sprintf('wps_%s_%s_%s', job.stage, job.cell, job.set);
files = dir(rf([f '_part*.mat']));
if exist(rf([f '.mat']), 'file')
    files = dir(rf([f '.mat']));
end
if isempty(files)
    error('wps_run_all:missing', 'No results for %s.', f);
end
runs = [];
for i = 1:numel(files)
    L = load(rf(files(i).name));
    if isempty(runs)
        runs = L.res.runs;
    else
        runs = [runs, L.res.runs]; %#ok<AGROW>
    end
end
[~, o] = sort([runs.seed]);
runs = runs(o);
if ~partial && ~isequal([runs.seed], sort(job.seeds))
    error('wps_run_all:seeds', '%s: %d of %d seeds.', f, numel(runs), numel(job.seeds));
end
end

function save_txt(f, txt)
fid = fopen(f, 'w');
fprintf(fid, '%s\n', txt);
fclose(fid);
end
