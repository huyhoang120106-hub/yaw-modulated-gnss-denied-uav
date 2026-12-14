function e2_jobs(part, nparts)
%E2_JOBS Stage E2 (analysis/staged/err/E2_criteria.md) flights for worker part of nparts: 60
%   conditions on seeds 92101-92160, design stream 3, all inside the E1 dev scope box
%   (results/e1_scope_dev.mat); without a scope, over the full E1 ranges. Design saved to
%   results/e2_design_dev.mat.
root = add_project_paths();
addpath(fullfile(root, 'experiments', 'p2'));
seeds = 92101:92160;
S = load(fullfile(root, 'results', 'e1_scope_dev.mat'));
if S.scope.n > 0
    D = e1_design(seeds, 3, S.scope.box, numel(seeds));
else
    D = e1_design(seeds, 3);
end
if part == 1
    save(fullfile(root, 'results', 'e2_design_dev.mat'), 'D', '-v7');
end
e2_run(part, nparts, 'dev', D);
end
