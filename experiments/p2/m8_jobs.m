function m8_jobs(part, nparts)
%M8_JOBS Stage M8 flights (M8_CELLS): worker part of nparts. Files results/env/m8_<tag>_cl<flyer>_<seed>.mat.
[conds, seeds, e_stop] = m8_cells();
env_run(part, nparts, 'm8', conds, seeds, {}, e_stop, [], []);
end
