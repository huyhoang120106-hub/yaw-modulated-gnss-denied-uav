function env1d_jobs(part, nparts)
%ENV1D_JOBS Stage ENV1d (analysis/staged/env/ENV1d_criteria.md): worker part of nparts over the
%   (flight type, seed) pairs of ENV1D_CELLS. Files results/env/env1d_<tag>_cl<main>_<seed>.mat. Resumable.
[conds, seeds, e_stop] = env1d_cells();
env_run(part, nparts, 'env1d', conds, seeds, {}, e_stop, [], []);
end
