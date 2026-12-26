function [conds, seeds, e_stop, cells, mains, core, hv] = g3f_cells()
%G3F_CELLS Stage G3f (analysis/staged/env/G3f_criteria.md): E1h (the user's estimator, final) against the
%   competitor set of 2026-11-15 (E0 PX4-style, A2, Crocoll's quadrotor VDM, IAE R-only / Q-only in both
%   readings, VB-AKF in both readings; each as its source), under the real coloured vibration (V1); closed loop,
%   each flies its own flight; light, moderate x vibration groups low / mid / high; G3d's path and branch;
%   seeds: dev block E 92401-92450 (purpose written before use: the comparison; never used for tuning).
%     hv  the core cells at the mid and high vibration (the decision cells, G3f_criteria.md)
c3 = g3d_cells();
[~, ~, e_stop] = g3d_cells();
cells = struct('wind', {}, 'speed', {}, 'model', {});
for m = {'vrlo', 'vrmid', 'vrhi'}
    for w = {'light', 'moderate'}
        cells(end + 1) = struct('wind', w{1}, 'speed', 5, 'model', ['tdb2a+' m{1}]); %#ok<AGROW>
    end
end
core = 1:numel(cells);
hv = 3:6;
mains = struct('name', {'e0p', 'linc', 'crc', 'iaer', 'iaert', 'iaeq', 'iaeqt', 'vb', 'vbt', 'e1h'});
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
seeds = 92401:92450;                % CHECK: dev block E (user 2026-11-15: dev range from 92201 on, in blocks of 50)
end
