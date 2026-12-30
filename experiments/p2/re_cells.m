function [conds, seeds, e_stop, cells, mains, core] = re_cells()
%RE_CELLS Stage RE (analysis/staged/env/RE_criteria.md), development part: E1he (E1hd with more rehearsal data from
%   the same flight: overlapping rehearsals every 10 s, 60 s long) flies G3f's cells and seeds (dev block E
%   92401-92450), paired with E1hd (set 'rd'), E1hr (set 'rh'), E1h and the competitors' G3f flights.
[c3, seeds, e_stop, cells, ~, core] = g3f_cells();
mains = struct('name', {'e1he'}, 'bank', {{'e1he'}});
t = c3(1);
conds = c3([]);
for ic = 1:numel(cells)
    c = t;
    c.wind = cells(ic).wind;
    c.speed = cells(ic).speed;
    c.model = cells(ic).model;
    c.main = 'e1he';
    c.bank = {'e1he'};
    conds(end + 1) = c; %#ok<AGROW>
end
end
