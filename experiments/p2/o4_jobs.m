function o4_jobs(part, nparts)
%O4_JOBS Stage O4 flights (O4_CELLS): worker part of nparts. Files results/env/o4_<tag>_cl<main>_<seed>.mat.
[conds, seeds, e_stop] = o4_cells();
env_run(part, nparts, 'o4', conds, seeds, {}, e_stop, [], []);
end
