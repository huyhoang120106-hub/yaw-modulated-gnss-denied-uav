function oh_jobs(part, nparts)
%OH_JOBS Stage OH flights (OH_CELLS): worker part of nparts. Files results/env/oh_<tag>_cl<main>_<seed>.mat.
[conds, seeds, e_stop] = oh_cells();
env_run(part, nparts, 'oh', conds, seeds, {}, e_stop, [], []);
end
