function rt_jobs(part, nparts)
%RT_JOBS Stage RT flights (RT_CELLS): worker part of nparts. Files results/env/rt_<tag>_cle1h_<seed>.mat.
[conds, seeds, e_stop] = rt_cells();
env_run(part, nparts, 'rt', conds, seeds, {}, e_stop, [], []);
end
