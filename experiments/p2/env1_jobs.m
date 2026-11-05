function env1_jobs(part, nparts, blk)
%ENV1_JOBS Stage ENV1 (analysis/staged/env/ENV1_criteria.md): worker part of nparts over the
%   (cell, seed) pairs of ENV1_CELLS. Files results/env/env1_<tag>_<seed>.mat. Resumable.
%   blk (optional): seed block 1..5 (10 seeds each, every cell), so that the run fills the design
%   seed-block by seed-block (execution order only; the design is unchanged).
[conds, bank, seeds, e_stop] = env1_cells();
if nargin > 2
    seeds = seeds((blk - 1)*10 + (1:10));
end
env_run(part, nparts, 'env1', conds, seeds, bank, e_stop);
end
