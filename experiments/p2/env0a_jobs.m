function env0a_jobs(part, nparts)
%ENV0A_JOBS Stage ENV0a (analysis/staged/env/ENV0a_criteria.md, revision 1): implementation checks
%   K1-K8 on dev seeds 92101-92110, worker part of nparts. Files results/env/env0a_<tag>_<seed>.mat.
s10 = 92101:92110;
s3 = 92101:92103;
env_run(part, nparts, 'env0a', struct('wind', 'light', 'speed', 5, 'model', 'base', 'yaw', 'Y012'), s10);
env_run(part, nparts, 'env0a', struct('wind', {'calm', 'steady5'}, 'speed', 5, 'model', {'lintruth', 'base'}, ...
    'yaw', 'Y0'), s10);   % K3, K4
env_run(part, nparts, 'env0a', struct('wind', 'light', 'speed', 5, 'model', 'base', 'yaw', {'Y1', 'Y2'}), s3);   % K8
end
