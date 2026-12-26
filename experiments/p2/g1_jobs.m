function g1_jobs(part, nparts)
%G1_JOBS Stage G1 flights (G1_CELLS): worker part of nparts. Files results/env/g1_<tag>_<seed>.mat.
[conds, seeds, e_stop, train_log] = g1_cells();
env_run(part, nparts, 'g1', conds, seeds, {}, e_stop, train_log, []);
end
