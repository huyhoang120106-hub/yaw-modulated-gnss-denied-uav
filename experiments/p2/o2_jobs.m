function o2_jobs(part, nparts)
%O2_JOBS Stage O2 flights (O2_CELLS): worker part of nparts. Files results/env/o2_<tag>_cl<main>_<seed>.mat.
[conds, seeds, e_stop] = o2_cells();
env_run(part, nparts, 'o2', conds, seeds, {}, e_stop, [], []);
end
