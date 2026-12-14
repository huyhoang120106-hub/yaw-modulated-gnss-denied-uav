function [conds, seeds, e_stop, cells, mains, core] = g3_cells()
%G3_CELLS Stage G3 (analysis/staged/env/G3_criteria.md): closed loop, each estimator flies its own flight
%   (same seed, wind, vibration and path), heading held, 5 m/s, GNSS velocity in the sensor stream
%   (draws after all others: the other estimators' flights are unchanged by it).
%     cells   light (MoTUS), moderate (WFIP2) x model base, vp015, vp085 (B2a post-filter vibration)
%     core    the vp015 and vp085 cells (the range of real PX4 vehicles, B2a); base reported only
%     mains   E0-std ('std'), kdall, khgm (with its components) and E1g ('e1g') flying
cells = struct('wind', {}, 'speed', {}, 'model', {});
for m = {'base', 'vp015', 'vp085'}
    for w = {'light', 'moderate'}
        cells(end + 1) = struct('wind', w{1}, 'speed', 5, 'model', m{1}); %#ok<AGROW>
    end
end
core = find(~strcmp({cells.model}, 'base'));
mains = struct('name', {'std', 'kdall', 'khgm', 'e1g'}, ...
    'bank', {{}, {}, {'khg025', 'khg05', 'khg1', 'khg2', 'khg4', 'khgm'}, {'e1g'}});
H = 300;                            % [s] CHECK: branch after the loss (as ENV-G); 1500 m at 5 m/s, far beyond L* (P2: 65-131 m)
conds = struct('wind', {}, 'speed', {}, 'model', {}, 'yaw', {}, 'horizon', {}, 'ctrl', {}, 'main', {}, ...
    'bank', {}, 'gv', {});
for ic = 1:numel(cells)
    for im = 1:numel(mains)
        conds(end + 1) = struct('wind', cells(ic).wind, 'speed', cells(ic).speed, 'model', cells(ic).model, ...
            'yaw', 'Y0', 'horizon', H, 'ctrl', 'est', 'main', mains(im).name, 'bank', {mains(im).bank}, ...
            'gv', true); %#ok<AGROW>
    end
end
seeds = 92133:92182;                % CHECK: dev seeds never flown (reserved for the withdrawn E1a set K), N = 50
e_stop = 1000;                      % [m] PLAN_ENV stop
end
