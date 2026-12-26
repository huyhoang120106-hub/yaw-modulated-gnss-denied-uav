function e1b_jobs(part, nparts)
%E1B_JOBS Stage E1b (analysis/staged/err/E1b_criteria.md): one-factor-at-a-time cases from the R0
%   corner, policies fixed / sA, seeds 92101-92120, worker part of nparts. Files
%   results/err/e1_e1b<case>_<policy>_<seed>.mat (E1_RUN naming, set = e1b<case>).
root = add_project_paths();
addpath(fullfile(root, 'experiments', 'p2'));
C = e1b_cases();
seeds = 92101:92120;
jobs = zeros(0, 2);
for ic = 1:numel(C)
    for is = 1:numel(seeds)
        jobs(end + 1, :) = [ic, is]; %#ok<AGROW>
    end
end
for j = part:nparts:size(jobs, 1)
    c = C(jobs(j, 1)).c;
    c.seed = seeds(jobs(j, 2));
    e1_run(1, 1, ['e1b' C(jobs(j, 1)).name], c, {'fixed', 'sA'});
end
end
