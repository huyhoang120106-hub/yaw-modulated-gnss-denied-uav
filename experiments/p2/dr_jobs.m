function dr_jobs(part, nparts)
%DR_JOBS Stage DR flights (DR_CELLS): worker part of nparts. Files results/env/dr_<tag>_cle1g_<seed>.mat.
[conds, seeds, e_stop, train_log] = dr_cells();
env_run(part, nparts, 'dr', conds, seeds, {}, e_stop, train_log, []);
end
