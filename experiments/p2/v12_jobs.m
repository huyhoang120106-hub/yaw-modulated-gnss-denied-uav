function v12_jobs(part, nparts)
%V12_JOBS Stage V12 flights (V12_CELLS): worker part of nparts. Files results/env/v12_<tag>_cl<main>_<seed>.mat.
[conds, seeds, e_stop] = v12_cells();
env_run(part, nparts, 'v12', conds, seeds, {}, e_stop, [], []);
end
