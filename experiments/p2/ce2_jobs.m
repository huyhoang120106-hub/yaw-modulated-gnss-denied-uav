function ce2_jobs(part, nparts)
%CE2_JOBS Stage CE2 flights (CE2_CELLS): worker part of nparts. Files results/env/ce2_<tag>_cl<oracle>_<seed>.mat.
[conds, seeds, e_stop] = ce2_cells();
env_run(part, nparts, 'ce2', conds, seeds, {}, e_stop, [], []);
end
