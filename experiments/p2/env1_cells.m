function [conds, bank, seeds, e_stop] = env1_cells()
%ENV1_CELLS Stage ENV1 design (analysis/staged/env/ENV1_criteria.md): 40 main cells (wind x speed,
%   model base) then 7 model-error cells (light, 5 m/s), all with the yaw branches Y012.
wind = {'calm', 'steady2', 'steady5', 'dry02', 'dry05', 'dry10', 'vk05', 'light', 'moderate', 'strong'};
speed = [2 5 8 10];             % [m/s] PLAN_ENV Section 3
conds = struct('wind', {}, 'speed', {}, 'model', {}, 'yaw', {});
for iw = 1:numel(wind)
    for iv = 1:numel(speed)
        conds(end + 1) = struct('wind', wind{iw}, 'speed', speed(iv), 'model', 'base', 'yaw', 'Y012'); %#ok<AGROW>
    end
end
for m = {'dp15', 'dm15', 'dp30', 'dm30', 'sh08', 'nocal', 'dT5'}
    conds(end + 1) = struct('wind', 'light', 'speed', 5, 'model', m{1}, 'yaw', 'Y012'); %#ok<AGROW>
end
bank = {'ins', 'hold', 'kd', 'kdnn', 'cons15', 'lin'};   % E0 (row 1) is A1
seeds = 92101:92150;
e_stop = 1000;                  % [m] PLAN_ENV Section 3 stop
end
