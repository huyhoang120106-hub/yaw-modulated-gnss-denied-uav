function [conds, bank, seeds, e_stop, kdvar] = env1b_cells()
%ENV1B_CELLS Stage ENV1b design (analysis/staged/env/ENV1b_criteria.md): 21 cells, heading held (Y0):
%   measured wind (light MoTUS, moderate / strong WFIP2) x 2 / 5 / 8 / 10 m/s; the 7 model-error cells
%   (light, 5 m/s); calm and steady 5 m/s at 10 m/s (where a fixed drag bias failed in ENV1).
conds = struct('wind', {}, 'speed', {}, 'model', {}, 'yaw', {});
for w = {'light', 'moderate', 'strong'}
    for v = [2 5 8 10]              % [m/s] PLAN_ENV speeds
        conds(end + 1) = struct('wind', w{1}, 'speed', v, 'model', 'base', 'yaw', 'Y0'); %#ok<AGROW>
    end
end
for m = {'dp15', 'dm15', 'dp30', 'dm30', 'sh08', 'nocal', 'dT5'}
    conds(end + 1) = struct('wind', 'light', 'speed', 5, 'model', m{1}, 'yaw', 'Y0'); %#ok<AGROW>
end
for w = {'calm', 'steady5'}
    conds(end + 1) = struct('wind', w{1}, 'speed', 10, 'model', 'base', 'yaw', 'Y0'); %#ok<AGROW>
end
bank = {'kd', 'kdall', 'kdwin', 'kdbnd', 'kdnis', 'cons15'};   % E0 (row 1) is A1
seeds = 92101:92150;                % dev (as ENV1)
e_stop = 1000;                      % [m] PLAN_ENV stop
kdvar = struct( ...
    'T_win', 60, ...                % [s] CHECK: ENV1b criteria (ENV1: kd's D_25 / D_50 gain is reached within ~20-100 s)
    'bound', [1.0 1.5], ...         % [-] CHECK: lo = nominal (E1b: under-estimated drag harmful), hi = C2's x1.5
    'nis_tau', 10, ...              % [s] CHECK: EMA time constant of the accelerometer NIS
    'nis_ratio', 2);                % [-] CHECK: released while the NIS EMA > 2 x its value at detection (rev. 1)
end
