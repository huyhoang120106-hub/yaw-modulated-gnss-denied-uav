function [conds, seeds, e_stop, cells, mains, core] = v12_cells()
%V12_CELLS Stage V12 (analysis/staged/env/V12_criteria.md): realistic coloured vibration (V1: real healthy
%   vehicles' vibration replayed, data/vib_real.csv) and E1j (V2: E1h with the block second-difference noise
%   estimate) against E1h, with E0 (PX4-style, e0p) as the reference; closed loop, each flies its own flight;
%   G3d's winds, path and branch; vibration groups low / mid / high (env_run 'vrlo' / 'vrmid' / 'vrhi');
%   seeds: dev block C 92301-92350 (purpose written before use: E1g optimisation V12).
c3 = g3d_cells();
[~, ~, e_stop] = g3d_cells();
cells = struct('wind', {}, 'speed', {}, 'model', {});
for m = {'vrlo', 'vrmid', 'vrhi'}
    for w = {'light', 'moderate'}
        cells(end + 1) = struct('wind', w{1}, 'speed', 5, 'model', ['tdb2a+' m{1}]); %#ok<AGROW>
    end
end
core = 1:numel(cells);
mains = struct('name', {'e1j', 'e1h', 'e0p'});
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
seeds = 92301:92350;                % CHECK: dev block C (user 2026-11-15: dev range from 92201 on, in blocks of 50)
end
