function g3d_jobs(part, nparts)
%G3D_JOBS Stage G3d flights (G3D_CELLS): worker part of nparts. Files results/env/g3d_<tag>_cl<main>_<seed>.mat.
[conds, seeds, e_stop] = g3d_cells();
env_run(part, nparts, 'g3d', conds, seeds, {}, e_stop, [], []);
end
