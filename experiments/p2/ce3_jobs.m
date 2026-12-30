function ce3_jobs(part, nparts)
%CE3_JOBS Stage CE3 flights (CE3_CELLS): worker part of nparts. Files results/env/ce3_<tag>_cle1hdo_dg_<seed>.mat.
[conds, seeds, e_stop] = ce3_cells();
env_run(part, nparts, 'ce3', conds, seeds, {}, e_stop, [], []);
end
