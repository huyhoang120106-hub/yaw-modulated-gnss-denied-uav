function env1c_jobs(part, nparts)
%ENV1C_JOBS Stage ENV1c (analysis/staged/env/ENV1c_criteria.md): worker part of nparts over the
%   (cell, seed) pairs of ENV1C_CELLS. Files results/env/env1c_<tag>_<seed>.mat. Resumable.
[conds, bank, seeds, e_stop] = env1c_cells();
env_run(part, nparts, 'env1c', conds, seeds, bank, e_stop, [], []);
end
