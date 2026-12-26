function ohr_jobs(part, nparts)
%OHR_JOBS Stage OHR flights (OHR_CELLS): worker part of nparts. Files results/env/ohr_<tag>_cl<main>_<seed>.mat.
[conds, seeds, e_stop] = ohr_cells();
env_run(part, nparts, 'ohr', conds, seeds, {}, e_stop, [], []);
end
