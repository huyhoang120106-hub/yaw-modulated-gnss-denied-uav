function [conds, seeds, e_stop, cells, mains] = sc_cells()
%SC_CELLS Stage SC (analysis/staged/env/SC_criteria.md): a scouting run before G3f (user 2026-11-17: "chạy thăm dò
%   trước đi"). E1h against the four strongest competitor flyers of the G3f pilot (IAE-R and VB-AKF, both
%   readings), real coloured vibration, mid and high groups, light and moderate wind; closed loop; G3d's path and
%   branch; seeds: dev block F 92451-92470 (20 seeds; purpose written before use: scouting; block E stays
%   untouched for G3f).
c3 = g3d_cells();
[~, ~, e_stop] = g3d_cells();
cells = struct('wind', {}, 'speed', {}, 'model', {});
for m = {'vrmid', 'vrhi'}
    for w = {'light', 'moderate'}
        cells(end + 1) = struct('wind', w{1}, 'speed', 5, 'model', ['tdb2a+' m{1}]); %#ok<AGROW>
    end
end
mains = struct('name', {'iaer', 'iaert', 'vb', 'vbt', 'e1h'});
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
seeds = 92451:92470;                % CHECK: dev block F, first 20 seeds (scouting)
end
