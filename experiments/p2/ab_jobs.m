function ab_jobs(part, nparts)
%AB_JOBS Stage AB flights (AB_CELLS): worker part of nparts. Files results/env/ab_<tag>_cl<flyer>_<seed>.mat.
[conds, seeds, e_stop] = ab_cells();
env_run(part, nparts, 'ab', conds, seeds, {}, e_stop, [], []);
end
