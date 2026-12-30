function envh_jobs(part, nparts)
%ENVH_JOBS Stage ENV-H: worker part of nparts over the (cell, seed) pairs of ENVH_CELLS.
%   Files results/env/envh_<tag>_<seed>.mat. Resumable.
[conds, seeds, e_stop] = envh_cells();
env_run(part, nparts, 'envh', conds, seeds, {}, e_stop, [], []);
end
