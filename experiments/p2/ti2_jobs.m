function ti2_jobs(part, nparts)
%TI2_JOBS Stage TI-2 flights (TI2_CELLS): worker part of nparts. Files results/env/ti2_<tag>_<seed>.mat.
[conds, seeds, e_stop, train_log] = ti2_cells();
env_run(part, nparts, 'ti2', conds, seeds, {}, e_stop, train_log, []);
end
