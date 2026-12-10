function sc_jobs(part, nparts)
%SC_JOBS Stage SC flights (SC_CELLS): worker part of nparts. Files results/env/sc_<tag>_cl<main>_<seed>.mat.
[conds, seeds, e_stop] = sc_cells();
env_run(part, nparts, 'sc', conds, seeds, {}, e_stop, [], []);
end
