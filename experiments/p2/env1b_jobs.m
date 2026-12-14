function env1b_jobs(part, nparts)
%ENV1B_JOBS Stage ENV1b (analysis/staged/env/ENV1b_criteria.md): worker part of nparts over the
%   (cell, seed) pairs of ENV1B_CELLS. Files results/env/env1b_<tag>_<seed>.mat. Resumable.
[conds, bank, seeds, e_stop, kdvar] = env1b_cells();
env_run(part, nparts, 'env1b', conds, seeds, bank, e_stop, [], kdvar);
end
