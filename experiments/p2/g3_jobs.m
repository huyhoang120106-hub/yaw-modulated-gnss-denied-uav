function g3_jobs(part, nparts)
%G3_JOBS Stage G3 flights (G3_CELLS): worker part of nparts. Files results/env/g3_<tag>_cl<main>_<seed>.mat.
[conds, seeds, e_stop] = g3_cells();
env_run(part, nparts, 'g3', conds, seeds, {}, e_stop, [], []);
end
