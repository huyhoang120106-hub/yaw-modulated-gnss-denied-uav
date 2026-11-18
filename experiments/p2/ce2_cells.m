function [conds, seeds, e_stop, cells, mains, core] = ce2_cells()
%CE2_CELLS Stage CE2 (analysis/staged/env/CE2_criteria.md): E1hd's ceiling on G3f's seeds. The oracles e1hdo_d (E1hd
%   with the truth drag law) and e1hdo_dwb (E1hd with the truth drag law and the state at the loss) fly G3f's cells
%   and seeds (dev block E 92401-92450), paired with E1hd (set 'rd') and the competitors' G3f flights.
[c3, seeds, e_stop, cells, ~, core] = g3f_cells();
mains = struct('name', {'e1hdo_d', 'e1hdo_dwb'});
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
end
