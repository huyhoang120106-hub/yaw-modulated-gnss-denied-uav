function env0b_jobs(part, nparts)
%ENV0B_JOBS Stage ENV0b checks N3 / N4 (analysis/staged/env/ENV0b_criteria.md): base and sh08, light,
%   5 m/s, Y0, seeds 92101-92110, bank {kd, kdnn}. Files results/env/env0b_<tag>_<seed>.mat.
env_run(part, nparts, 'env0b', struct('wind', 'light', 'speed', 5, 'model', {'base', 'sh08'}, 'yaw', 'Y0'), ...
    92101:92110, {'kd', 'kdnn'});
end
