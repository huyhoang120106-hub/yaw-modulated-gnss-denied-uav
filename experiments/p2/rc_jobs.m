function rc_jobs(part, nparts)
%RC_JOBS Stage RC flights (RC_CELLS): worker part of nparts. Files results/env/nm_<tag>_Y0_cl<member>_<seed>.mat.
[conds, seeds, e_stop] = rc_cells();
env_run(part, nparts, 'nm', conds, seeds, {}, e_stop, [], []);
end
