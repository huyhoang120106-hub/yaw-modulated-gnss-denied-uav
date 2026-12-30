function [conds, seeds, e_stop, cells, mains, core] = o4_cells()
%O4_CELLS Stage O4 (analysis/staged/env/O4_criteria.md): E1i (E1h with the filter-error drag calibration,
%   E1G_DRAGFIT_FEM) against E1h, closed loop, each flies its own flight; G3d's cells, path and branch
%   (the flight is unchanged: no added manoeuvre); seeds: dev block B 92251-92300 (purpose written before
%   use: E1g optimisation O4).
[c3, ~, e_stop, cells, ~, core] = g3d_cells();
mains = struct('name', {'e1i', 'e1h'});
for i = 1:numel(mains)
    mains(i).bank = {mains(i).name};
end
conds = c3([]);
for ic = 1:numel(cells)
    for im = 1:numel(mains)
        c = c3(1);
        c.wind = cells(ic).wind;
        c.speed = cells(ic).speed;
        c.model = cells(ic).model;
        c.main = mains(im).name;
        c.bank = mains(im).bank;
        conds(end + 1) = c; %#ok<AGROW>
    end
end
seeds = 92251:92300;                % CHECK: dev block B (user 2026-11-15: dev range from 92201 on, in blocks of 50)
end
