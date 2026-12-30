function nm_jobs(part, nparts, step)
%NM_JOBS Stage NM flights (NM_CELLS(step), default step 1): worker part of nparts. Files
%   results/env/nm_<tag>_cl<flyer>_<seed>.mat.
if nargin < 3
    step = 1;
end
[conds, seeds, e_stop] = nm_cells(step);
env_run(part, nparts, 'nm', conds, seeds, {}, e_stop, [], []);
end
