function g3c_jobs(part, nparts)
%G3C_JOBS Stage G3c flights (G3C_CELLS): worker part of nparts. Files results/env/g3c_<tag>_cl<main>_<seed>.mat.
[conds, seeds, e_stop] = g3c_cells();
env_run(part, nparts, 'g3c', conds, seeds, {}, e_stop, [], []);
end
