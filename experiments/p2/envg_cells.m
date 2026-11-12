function [conds, seeds, e_stop, fac] = envg_cells()
%ENVG_CELLS Stage ENV-G pilot (analysis/staged/env/ENVG_criteria.md): drag scale held at the airframe
%   value, gust intensity chosen from the GNSS phase. Replay (truth controller), heading held, 5 m/s,
%   300 s branch. Bank on the same flight: kdall; khg025 ... khg4 (E0 with the gust intensity x fac,
%   drag scale held); khgm (their mixture, weights from the GNSS-phase likelihood, frozen at detection).
conds = struct('wind', {}, 'speed', {}, 'model', {}, 'yaw', {}, 'horizon', {}, 'ctrl', {}, 'main', {}, 'bank', {});
H = 300;                            % [s] CHECK: branch length (as ENV-D / ENV-E)
fac = [0.25 0.5 1 2 4];             % [-] CHECK: gust-intensity factors of the khg* components (as ENV1c)
for w = {'calm', 'steady5', 'dry05', 'dry10', 'vk05', 'light', 'moderate'}
    conds(end + 1) = struct('wind', w{1}, 'speed', 5, 'model', 'base', 'yaw', 'Y0', 'horizon', H, ...
        'ctrl', 'truth', 'main', 'std', 'bank', {{'kdall', 'khg025', 'khg05', 'khg1', 'khg2', 'khg4', 'khgm'}}); %#ok<AGROW>
end
seeds = 92101:92108;                % dev seeds (pilot, N = 8 per cell)
e_stop = 1000;                      % [m] PLAN_ENV stop
end
