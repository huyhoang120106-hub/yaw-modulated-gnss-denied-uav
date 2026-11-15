function g3e_jobs(part, nparts)
%G3E_JOBS Stage G3e flights (G3E_CELLS, the new flyers only): worker part of nparts.
%   Files results/env/g3e_<tag>_cl<main>_<seed>.mat.
[conds, seeds, e_stop] = g3e_cells();
env_run(part, nparts, 'g3e', conds, seeds, {}, e_stop, [], []);
end
