function g3f_jobs(part, nparts)
%G3F_JOBS Stage G3f flights (G3F_CELLS): worker part of nparts. Files results/env/g3f_<tag>_cl<main>_<seed>.mat.
[conds, seeds, e_stop] = g3f_cells();
env_run(part, nparts, 'g3f', conds, seeds, {}, e_stop, [], []);
end
