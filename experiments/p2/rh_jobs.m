function rh_jobs(part, nparts)
%RH_JOBS Stage RH development flights (RH_CELLS): worker part of nparts. Files results/env/rh_<tag>_cle1hr_<seed>.mat.
[conds, seeds, e_stop] = rh_cells();
env_run(part, nparts, 'rh', conds, seeds, {}, e_stop, [], []);
end
