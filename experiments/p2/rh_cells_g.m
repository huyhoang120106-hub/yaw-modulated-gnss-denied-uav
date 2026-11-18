function [conds, seeds, e_stop, cells, mains, core] = rh_cells_g()
%RH_CELLS_G Stages RH / RD (analysis/staged/env/RD_criteria.md), decision part: E1hd (the decision flyer), E1hr, E1h
%   and the four strongest
%   competitors (IAE-R, IAE-R(s), VB, VB(s): the best competitor in every G3f cell) each fly their own flight on
%   G3f's cells and NEW seeds, dev block G 92501-92550 (never used before; purpose written before use: the RH
%   decision).
[c3, ~, e_stop, cells, ~, core] = g3f_cells();
mains = struct('name', {'iaer', 'iaert', 'vb', 'vbt', 'e1h', 'e1hr', 'e1hd'});
for i = 1:numel(mains)
    mains(i).bank = {mains(i).name};
end
t = c3(1);
conds = c3([]);
for ic = 1:numel(cells)
    for im = 1:numel(mains)
        c = t;
        c.wind = cells(ic).wind;
        c.speed = cells(ic).speed;
        c.model = cells(ic).model;
        c.main = mains(im).name;
        c.bank = mains(im).bank;
        conds(end + 1) = c; %#ok<AGROW>
    end
end
seeds = 92501:92550;                % CHECK: dev block G (new; user 2026-11-17: the decision on seeds never seen)
end
