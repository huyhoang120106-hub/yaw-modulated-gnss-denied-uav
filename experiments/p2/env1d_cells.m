function [conds, seeds, e_stop, cells, mains] = env1d_cells()
%ENV1D_CELLS Stage ENV1d design (analysis/staged/env/ENV1d_criteria.md): closed-loop flights, the
%   controller on the estimate from take-off. 20 cells (heading held, 600 s after the loss) x 4 flying
%   estimators (mains): E0-std, kdall, kd, cons15; passive members on each flight.
%   cells: the 20 (wind, speed, model) cells; conds: the 80 flight types (cell x main) for ENV_RUN.
cells = struct('wind', {}, 'speed', {}, 'model', {});
for w = {'light', 'moderate', 'strong'}
    for v = [2 5 8 10]              % [m/s] PLAN_ENV speeds
        cells(end + 1) = struct('wind', w{1}, 'speed', v, 'model', 'base'); %#ok<AGROW>
    end
end
for m = {'dp30', 'dm30', 'sh08'}
    cells(end + 1) = struct('wind', 'light', 'speed', 5, 'model', m{1}); %#ok<AGROW>
end
for w = {'calm', 'steady5'}
    cells(end + 1) = struct('wind', w{1}, 'speed', 10, 'model', 'base'); %#ok<AGROW>
end
for w = {'dry02', 'dry10', 'vk05'}
    cells(end + 1) = struct('wind', w{1}, 'speed', 5, 'model', 'base'); %#ok<AGROW>
end
% flying estimator and the passive members on its flight ('std' / 'kd' are copied from the main filter
% at detection, valid only while the main filter is E0 up to detection; 'stdp' is flown from the start)
mains = struct('name', {'std', 'kdall', 'kd', 'cons15'}, ...
    'bank', {{'kd', 'kdall', 'cons15'}, {'stdp'}, {'std'}, {'stdp'}});
conds = struct('wind', {}, 'speed', {}, 'model', {}, 'yaw', {}, 'ctrl', {}, 'main', {}, 'bank', {});
for ic = 1:numel(cells)
    for im = 1:numel(mains)
        conds(end + 1) = struct('wind', cells(ic).wind, 'speed', cells(ic).speed, 'model', cells(ic).model, ...
            'yaw', 'Y0', 'ctrl', 'est', 'main', mains(im).name, 'bank', {mains(im).bank}); %#ok<AGROW>
    end
end
seeds = 92101:92150;                % dev (as ENV1 - ENV1c: the replay flights of ENV1b / ENV1c pair by seed)
e_stop = 1000;                      % [m] PLAN_ENV stop
end
