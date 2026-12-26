function ti2v_jobs(part, nparts)
%TI2V_JOBS Stage TI-2V flights (TI2V_CELLS): worker part of nparts. Files results/env/ti2v_<tag>_<seed>.mat.
[conds, seeds, e_stop, train_log] = ti2v_cells();
env_run(part, nparts, 'ti2v', conds, seeds, {}, e_stop, train_log, []);
end
