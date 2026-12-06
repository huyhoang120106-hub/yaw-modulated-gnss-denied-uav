function rd_jobs(part, nparts)
%RD_JOBS Stage RD development flights (RD_CELLS): worker part of nparts. Files results/env/rd_<tag>_cle1hd_<seed>.mat.
[conds, seeds, e_stop] = rd_cells();
env_run(part, nparts, 'rd', conds, seeds, {}, e_stop, [], []);
end
