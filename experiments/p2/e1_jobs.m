function e1_jobs(part, nparts, set)
%E1_JOBS Stage E1 (analysis/staged/err/E1_criteria.md) flights for worker part of nparts.
%   set 'dev': seeds 92101-92200, design stream 1. set 'confirm': seeds 94001-94100, design
%   stream 2, 60 conditions inside the dev scope box (results/e1_scope_dev.mat from CHECK_E1('dev'))
%   and 40 outside. The design is saved to results/e1_design_<set>.mat.
root = add_project_paths();
addpath(fullfile(root, 'experiments', 'p2'));
switch set
    case 'dev'
        D = e1_design(92101:92200, 1);
    case 'confirm'
        S = load(fullfile(root, 'results', 'e1_scope_dev.mat'));
        D = e1_design(94001:94100, 2, S.scope.box, 60);
    otherwise
        error('e1_jobs:set', 'unknown set %s', set);
end
if part == 1
    save(fullfile(root, 'results', sprintf('e1_design_%s.mat', set)), 'D', '-v7');
end
e1_run(part, nparts, set, D);
end
