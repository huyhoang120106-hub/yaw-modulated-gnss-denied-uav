function mr_jobs(part, nparts)
%MR_JOBS Stage MR flights (MR_CELLS): worker part of nparts. Files results/env/mr_<tag>_cl<flyer>_<seed>.mat.
[conds, seeds, e_stop] = mr_cells();
env_run(part, nparts, 'mr', conds, seeds, {}, e_stop, [], []);
end
