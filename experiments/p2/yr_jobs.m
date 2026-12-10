function yr_jobs(part, nparts)
%YR_JOBS Stage YR flights (YR_CELLS): worker part of nparts. Files results/env/yr_<tag>_cl<flyer>_<seed>.mat.
[conds, seeds, e_stop] = yr_cells();
env_run(part, nparts, 'yr', conds, seeds, {}, e_stop, [], []);
end
