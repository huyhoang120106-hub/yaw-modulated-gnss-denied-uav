function rhg_jobs(part, nparts)
%RHG_JOBS Stage RH decision flights (RH_CELLS_G, new seeds 92501-92550): worker part of nparts.
%   Files results/env/rhg_<tag>_cl<flyer>_<seed>.mat.
[conds, seeds, e_stop] = rh_cells_g();
env_run(part, nparts, 'rhg', conds, seeds, {}, e_stop, [], []);
end
