function [conds, seeds, e_stop, cells, mains, core] = rd_cells()
%RD_CELLS Stage RD (analysis/staged/env/RD_criteria.md), development part: E1hd (E1hr + the drift learned in its
%   rehearsals removed after the loss) flies G3f's cells and seeds (dev block E 92401-92450), paired with E1h, E1hr
%   (set 'rh') and the competitors' G3f flights. Development only: the decision is made on new seeds (RH_CELLS_G).
[c3, seeds, e_stop, cells, ~, core] = g3f_cells();
mains = struct('name', {'e1hd'}, 'bank', {{'e1hd'}});
t = c3(1);
conds = c3([]);
for ic = 1:numel(cells)
    c = t;
    c.wind = cells(ic).wind;
    c.speed = cells(ic).speed;
    c.model = cells(ic).model;
    c.main = 'e1hd';
    c.bank = {'e1hd'};
    conds(end + 1) = c; %#ok<AGROW>
end
end
