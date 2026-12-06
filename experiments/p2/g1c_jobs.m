function g1c_jobs(part, nparts)
%G1C_JOBS Stage G1c flights (G1C_CELLS): worker part of nparts. Files results/env/g1c_<tag>_cle1g_<seed>.mat.
[conds, seeds, e_stop, train_log] = g1c_cells();
env_run(part, nparts, 'g1c', conds, seeds, {}, e_stop, train_log, []);
end
