function env_nn_jobs(part, nparts)
%ENV_NN_JOBS Stage ENV0b (analysis/staged/env/ENV0b_criteria.md): training flights of the hybrid drag
%   residual. Truth laws base (CB) and sh08 (linear share 0.8); dev training seeds 92151-92200, calm
%   air (drag-calibration flights), speed 2 / 5 / 8 / 10 m/s cycled over the seeds; the GNSS phase only
%   (bank {}: E0 alone, branch of 1 s after the loss); 10 Hz samples.
%   Files results/env/nntrain_<tag>_<seed>.mat.
seeds = 92151:92200;
sp = [2 5 8 10];                % [m/s] PLAN_ENV speeds
for law = {'base', 'sh08'}
    for i = 1:numel(seeds)
        c = struct('wind', 'calm', 'speed', sp(mod(i - 1, 4) + 1), 'model', law{1}, ...
            'yaw', 'Y0', 'horizon', 1);
        if mod(i - 1, nparts) + 1 == part
            env_run(1, 1, 'nntrain', c, seeds(i), {}, [], 0.1);   % [s] NUMERIC: 10 Hz samples
        end
    end
end
end
