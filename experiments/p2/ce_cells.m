function [conds, seeds, e_stop, cells, mains, core] = ce_cells()
%CE_CELLS Stage CE (analysis/staged/env/CE_criteria.md): the ceiling on G3f's own flights. The two OHR oracles
%   (e1ho_d: the truth drag law; e1ho_dwb: the truth drag law and, at the loss, the best predictor of the coming
%   wind, the truth accelerometer bias and tilt, with the covariance they imply) fly G3f's cells and seeds (dev
%   block E 92401-92450), so that E1h, the nine competitors and the ceiling are paired flight by flight.
[c3, seeds, e_stop, cells, ~, core] = g3f_cells();
mains = struct('name', {'e1ho_d', 'e1ho_dwb'});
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
