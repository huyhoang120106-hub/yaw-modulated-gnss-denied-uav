function [conds, seeds, e_stop] = envd_cells()
%ENVD_CELLS Stage ENV-D pilot (analysis/staged/env/ENVD_criteria.md): who flies the vehicle after the
%   loss? Per wind (light, moderate; 5 m/s; heading held; 300 s branch) three flights per seed:
%     T  controller on the truth (open-loop replay, as ENV1-ENV1c); passive E0 (main), kd, kdall
%     E  controller on E0-std (closed loop); passive kdall
%     K  controller on kdall (closed loop); passive E0-std ('stdp')
conds = struct('wind', {}, 'speed', {}, 'model', {}, 'yaw', {}, 'horizon', {}, 'ctrl', {}, 'main', {}, 'bank', {});
H = 300;                            % [s] CHECK: pilot branch length (D25 / D50 are reached well before)
for w = {'light', 'moderate'}
    conds(end + 1) = struct('wind', w{1}, 'speed', 5, 'model', 'base', 'yaw', 'Y0', 'horizon', H, ...
        'ctrl', 'truth', 'main', 'std', 'bank', {{'kd', 'kdall'}}); %#ok<AGROW>
    conds(end + 1) = struct('wind', w{1}, 'speed', 5, 'model', 'base', 'yaw', 'Y0', 'horizon', H, ...
        'ctrl', 'est', 'main', 'std', 'bank', {{'kdall'}}); %#ok<AGROW>
    conds(end + 1) = struct('wind', w{1}, 'speed', 5, 'model', 'base', 'yaw', 'Y0', 'horizon', H, ...
        'ctrl', 'est', 'main', 'kdall', 'bank', {{'stdp'}}); %#ok<AGROW>
end
seeds = 92101:92108;                % dev seeds (pilot, N = 8 per wind)
e_stop = 1000;                      % [m] PLAN_ENV stop
end
