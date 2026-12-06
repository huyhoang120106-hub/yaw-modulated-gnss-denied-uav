function e3_jobs(part, nparts)
%E3_JOBS Stage E3 (analysis/staged/err/E3_criteria.md): E0-kd on E1b cases, worker part of nparts.
%   E0-kd x {fixed, sA} on base, sig10, sig20, um30, up30, sh08, caloff; E0-kd x sC on base, sig10,
%   sig20; seeds 92101-92120. Files results/err/e1_e3<case>_<policy>_<seed>.mat.
root = add_project_paths();
addpath(fullfile(root, 'experiments', 'p2'));
C = e1b_cases();
seeds = 92101:92120;
J = struct('case', {}, 'pols', {});
for nm = {'base', 'sig10', 'sig20', 'um30', 'up30', 'sh08', 'caloff'}
    pols = {'fixed', 'sA'};
    if any(strcmp(nm{1}, {'base', 'sig10', 'sig20'}))
        pols{end + 1} = 'sC'; %#ok<AGROW>
    end
    J(end + 1) = struct('case', nm{1}, 'pols', {pols}); %#ok<AGROW>
end
jobs = zeros(0, 2);
for ij = 1:numel(J)
    for is = 1:numel(seeds)
        jobs(end + 1, :) = [ij, is]; %#ok<AGROW>
    end
end
for j = part:nparts:size(jobs, 1)
    q = J(jobs(j, 1));
    c = C(strcmp({C.name}, q.case)).c;
    c.seed = seeds(jobs(j, 2));
    c.estimator = 'kd';
    e1_run(1, 1, ['e3' q.case], c, q.pols);
end
end
