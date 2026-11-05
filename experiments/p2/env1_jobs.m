function env1_jobs(part, nparts)
%ENV1_JOBS Stage ENV1 (analysis/staged/env/ENV1_criteria.md): worker part of nparts over the
%   (cell, seed) pairs of ENV1_CELLS. Files results/env/env1_<tag>_<seed>.mat. Resumable.
[conds, bank, seeds, e_stop] = env1_cells();
env_run(part, nparts, 'env1', conds, seeds, bank, e_stop);
end
