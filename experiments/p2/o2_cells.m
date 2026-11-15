function [conds, seeds, e_stop, cells, mains, core] = o2_cells()
%O2_CELLS Stage O2 (analysis/staged/env/O2_criteria.md): E1h (E1g with the gust sigma and tau measured,
%   E1H_WIND) against E1g and E0+noise, closed loop, each flies its own flight; G3d's cells, path and
%   branch; seeds: dev block A 92201-92250 (purpose written before use: E1g optimisation O2).
[c3, ~, e_stop, cells, ~, core] = g3d_cells();
mains = struct('name', {'e1h', 'e1g', 'e0c'});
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
seeds = 92201:92250;                % CHECK: dev block A (user 2026-11-15: dev range from 92201 on, in blocks of 50)
end
