function [T, txt] = wpt_run_all(stage)
%WPT_RUN_ALL WP-T end to end (criterion: analysis/decision_criterion_wpt.md).
%   [T, txt] = WPT_RUN_ALL() runs every cell (WPT_RUN, development then fresh
%   seeds; resumes), summarizes (WPT_SUMMARY) into results/wpt_summary.md and
%   results/wpt_summary.mat, and draws figures/fig_wpt_tsafe. WPT_RUN_ALL('summary')
%   only summarizes the existing files. The reference cell (G1, sigma_u 1.5) takes
%   its development runs from results/wpc2_H1.mat (WPC2_RUN_ALL), which the same
%   code reproduces (tests/test_wpt.m). Part files of parallel workers
%   (WPT_RUN(i, set, part, nparts)) are merged first when the cell file is missing.
root = add_project_paths();
for d = {'wpr', 'wpc', 'wpc2', 'wpc3', 'wpt'}
    addpath(fullfile(root, 'experiments', d{1}));
end
addpath(fullfile(root, 'figures'));
p = params_default();
w = wpr_params(p);
t = wpt_params(p, w);
run = nargin < 1 || ~strcmp(stage, 'summary');
nc = numel(t.cells);
dev = cell(1, nc);
fresh = cell(1, nc);
for i = 1:nc
    c = t.cells(i);
    for set = {'dev', 'fresh'}
        f = fullfile(root, 'results', sprintf('wpt_%s_%s.mat', c.name, set{1}));
        if strcmp(set{1}, 'dev') && strcmp(c.level, t.ref_level) && abs(c.sigma - t.ref_sigma) < 1e-12
            f = fullfile(root, 'results', t.ref_dev_file);
        else
            parts = dir(strrep(f, '.mat', '_part*.mat'));
            if ~isempty(parts) && ~exist(f, 'file')
                wpr_merge(fullfile(root, 'results', {parts.name}), f);
            end
            if run
                wpt_run(i, set{1});
            end
        end
        L = load(f);
        if strcmp(set{1}, 'dev')
            dev{i} = L.res;
        else
            fresh{i} = L.res;
        end
    end
end
[T, txt] = wpt_summary(t, dev, fresh, fullfile(root, 'results', 'wpt_summary.md'));
for i = 1:numel(T)                  % function handles (k(t)) cannot be saved to a MAT file
    T(i).S1 = rmfield(T(i).S1, 'kfun');
    T(i).S = rmfield(T(i).S, 'kfun');
    if T(i).recal
        T(i).S2 = rmfield(T(i).S2, 'kfun');
    end
end
cells = t.cells; %#ok<NASGU>
save(fullfile(root, 'results', 'wpt_summary.mat'), 'T', 'cells', '-v7');
fig_wpt_tsafe(fullfile(root, 'results', 'wpt_summary.mat'));
fprintf('%s\n', txt);
end
