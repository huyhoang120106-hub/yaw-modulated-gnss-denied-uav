function [conds, seeds, e_stop, cells, mains, core] = ab_cells()
%AB_CELLS Stage AB (analysis/staged/env/AB_criteria.md): ablation of E1h on G3f's own flights. e1hg = E1h without its
%   gust measurement (sigma, tau nominal, as the competitors'); e1hn = E1h without its noise awareness (nominal
%   accelerometer R). Each flies G3f's cells and seeds (dev block E 92401-92450), paired with E1h and the nine
%   competitors flight by flight.
[c3, seeds, e_stop, cells, ~, core] = g3f_cells();
mains = struct('name', {'e1hg', 'e1hn'});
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
