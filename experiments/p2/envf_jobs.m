function envf_jobs(part, nparts)
%ENVF_JOBS Stage ENV-F diagnosis: worker part of nparts over the (cell, seed) pairs of ENVF_CELLS.
%   Files results/env/envf_<tag>_<seed>.mat. Resumable.
[conds, seeds, e_stop] = envf_cells();
env_run(part, nparts, 'envf', conds, seeds, {}, e_stop, [], []);
end
