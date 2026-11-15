function v3_jobs(part, nparts)
%V3_JOBS Stage V3 flights (V3_CELLS): worker part of nparts. Files results/env/v3_<tag>_cl<main>_<seed>.mat.
[conds, seeds, e_stop] = v3_cells();
env_run(part, nparts, 'v3', conds, seeds, {}, e_stop, [], []);
end
