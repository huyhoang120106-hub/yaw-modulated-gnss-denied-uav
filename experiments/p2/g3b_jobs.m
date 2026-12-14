function g3b_jobs(part, nparts)
%G3B_JOBS Stage G3b flights (G3B_CELLS): worker part of nparts. Files results/env/g3b_<tag>_cl<main>_<seed>.mat.
[conds, seeds, e_stop] = g3b_cells();
env_run(part, nparts, 'g3b', conds, seeds, {}, e_stop, [], []);
end
