function envg_jobs(part, nparts)
%ENVG_JOBS Stage ENV-G pilot: worker part of nparts over the (cell, seed) pairs of ENVG_CELLS.
%   Files results/env/envg_<tag>_<seed>.mat. Resumable.
[conds, seeds, e_stop] = envg_cells();
env_run(part, nparts, 'envg', conds, seeds, {}, e_stop, [], []);
end
