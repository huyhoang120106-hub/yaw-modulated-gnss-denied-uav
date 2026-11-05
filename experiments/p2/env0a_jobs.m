function env0a_jobs(part, nparts)
%ENV0A_JOBS Stage ENV0a (analysis/staged/env/ENV0a_criteria.md): implementation checks K1-K7 on dev
%   seeds 92101-92110, worker part of nparts. Files results/env/env0a_<tag>_<seed>.mat.
seeds = 92101:92110;
conds = struct('wind', {'light', 'light', 'light', 'calm', 'steady5'}, ...
    'speed', {5, 5, 5, 5, 5}, ...
    'model', {'base', 'base', 'base', 'lintruth', 'base'}, ...
    'yaw', {'Y0', 'Y1', 'Y2', 'Y0', 'Y0'});   % K1/K2/K7, K5, K6, K3, K4
env_run(part, nparts, 'env0a', conds, seeds);
end
