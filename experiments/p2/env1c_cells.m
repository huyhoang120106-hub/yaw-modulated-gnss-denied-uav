function [conds, bank, seeds, e_stop, comp, B] = env1c_cells()
%ENV1C_CELLS Stage ENV1c design (analysis/staged/env/ENV1c_criteria.md): the 21 ENV1b cells plus three
%   synthetic turbulence cells of known intensity (Dryden 0.2 and 1.0 m/s, von Karman 0.5 m/s, mean
%   2 m/s, at 5 m/s); heading held (Y0). comp: the kdgm components in bank order with their gust-model
%   factors. B: the safe-distance predictor settings (part B).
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
for w = {'dry02', 'dry10', 'vk05'}
    conds(end + 1) = struct('wind', w{1}, 'speed', 5, 'model', 'base', 'yaw', 'Y0'); %#ok<AGROW>
end
bank = {'kd', 'kdall', 'kdg025', 'kdg05', 'kdg2', 'kdg4', 'kdgm'};   % E0 (row 1) is A1
comp = struct('name', {'kdall', 'kdg025', 'kdg05', 'kdg2', 'kdg4'}, 'f', {1, 0.25, 0.5, 2, 4});
seeds = 92101:92150;                % dev (as ENV1 / ENV1b)
e_stop = 1000;                      % [m] PLAN_ENV stop
B = struct( ...
    'alpha', 0.05, ...              % [-] CHECK: miscoverage of the safe-distance predictor (95 %)
    'k_chi', sqrt(-2*log(0.05)), ...% [-] NUMERIC: 2-D Gaussian 95 % radius in units of sigma (chi2_2 quantile, 2.448)
    'cal', 92101:92125, ...         % CHECK: dev split, calibration half
    'eva', 92126:92150, ...         % CHECK: dev split, evaluation half
    'n_bin_min', 20);               % [-] CHECK: fewest calibration flights for a per-gust-model factor
end
