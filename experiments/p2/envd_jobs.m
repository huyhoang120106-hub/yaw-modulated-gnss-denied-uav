function envd_jobs(part, nparts)
%ENVD_JOBS Stage ENV-D pilot: worker part of nparts over the (cell, seed) pairs of ENVD_CELLS.
%   Files results/env/envd_<tag>[_cl<main>]_<seed>.mat. Resumable.
[conds, seeds, e_stop] = envd_cells();
env_run(part, nparts, 'envd', conds, seeds, {}, e_stop, [], []);
end
