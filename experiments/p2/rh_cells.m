function [conds, seeds, e_stop, cells, mains, core] = rh_cells()
%RH_CELLS Stage RH (analysis/staged/env/RH_criteria.md), development part: E1hr (E1h + rehearsed outages choosing
%   its post-loss gust model) flies G3f's cells and seeds (dev block E 92401-92450), paired with E1h and the
%   competitors' G3f flights. Development only: the decision is made on new seeds (RH_CELLS_G).
[c3, seeds, e_stop, cells, ~, core] = g3f_cells();
mains = struct('name', {'e1hr'}, 'bank', {{'e1hr'}});
t = c3(1);
conds = c3([]);
for ic = 1:numel(cells)
    c = t;
    c.wind = cells(ic).wind;
    c.speed = cells(ic).speed;
    c.model = cells(ic).model;
    c.main = 'e1hr';
    c.bank = {'e1hr'};
    conds(end + 1) = c; %#ok<AGROW>
end
end
