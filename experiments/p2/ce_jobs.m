function ce_jobs(part, nparts)
%CE_JOBS Stage CE flights (CE_CELLS): worker part of nparts. Files results/env/ce_<tag>_cl<oracle>_<seed>.mat.
[conds, seeds, e_stop] = ce_cells();
env_run(part, nparts, 'ce', conds, seeds, {}, e_stop, [], []);
end
