function enve_jobs(part, nparts)
%ENVE_JOBS Stage ENV-E pilot: worker part of nparts over the (flight type, seed) pairs of ENVE_CELLS.
%   Files results/env/enve_<tag>_cl<main>_<seed>.mat. Resumable.
[conds, seeds, e_stop] = enve_cells();
env_run(part, nparts, 'enve', conds, seeds, {}, e_stop, [], []);
end
