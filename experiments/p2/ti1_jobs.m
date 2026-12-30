function ti1_jobs(part, nparts)
%TI1_JOBS Stage TI-1 flights (TI1_CELLS): worker part of nparts. Files results/env/ti1_<tag>_<seed>.mat.
[conds, seeds, e_stop, train_log] = ti1_cells();
env_run(part, nparts, 'ti1', conds, seeds, {}, e_stop, train_log, []);
end
