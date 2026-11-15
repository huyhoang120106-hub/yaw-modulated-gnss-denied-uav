function [conds, seeds, e_stop, cells, mains, core] = ohr_cells()
%OHR_CELLS Stage OHR (analysis/staged/env/OHR_criteria.md): headroom of E1h under the real coloured vibration
%   (V1), measured with ORACLES (truth given to E1h for the measurement only; never an estimator): e1ho_d the
%   truth drag law; e1ho_dwb the truth drag law and, at the loss, the best predictor of the coming wind (the
%   truth's 10 s low-pass), the truth accelerometer bias and tilt, with the covariance they imply; against E1h. Closed loop, each flies its own
%   flight; light, moderate x vibration groups low / mid / high; seeds: dev block D 92351-92400 (purpose
%   written before use: E1h headroom).
c3 = g3d_cells();
[~, ~, e_stop] = g3d_cells();
cells = struct('wind', {}, 'speed', {}, 'model', {});
for m = {'vrlo', 'vrmid', 'vrhi'}
    for w = {'light', 'moderate'}
        cells(end + 1) = struct('wind', w{1}, 'speed', 5, 'model', ['tdb2a+' m{1}]); %#ok<AGROW>
    end
end
core = 1:numel(cells);
mains = struct('name', {'e1h', 'e1ho_d', 'e1ho_dwb'});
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
seeds = 92351:92400;                % CHECK: dev block D (user 2026-11-15: dev range from 92201 on, in blocks of 50)
end
