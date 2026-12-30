function [conds, seeds, e_stop, cells, mains, core] = ce3_cells()
%CE3_CELLS Stage CE3 (analysis/staged/env/CE3_criteria.md): is E1hd's moderate-wind gap the gust model? The oracle
%   e1hdo_dg (E1hd with the truth drag law and the gust model fitted to the truth wind) flies G3f's three
%   moderate-wind cells and seeds (dev block E 92401-92450), paired with E1hd (set 'rd'), CE2's oracles (set 'ce2')
%   and the competitors' G3f flights.
[c3, seeds, e_stop, cells0, ~] = g3f_cells();
cells = cells0(strcmp({cells0.wind}, 'moderate'));
core = 1:numel(cells);
mains = struct('name', {'e1hdo_dg'}, 'bank', {{'e1hdo_dg'}});
t = c3(1);
conds = c3([]);
for ic = 1:numel(cells)
    c = t;
    c.wind = cells(ic).wind;
    c.speed = cells(ic).speed;
    c.model = cells(ic).model;
    c.main = 'e1hdo_dg';
    c.bank = {'e1hdo_dg'};
    conds(end + 1) = c; %#ok<AGROW>
end
end
