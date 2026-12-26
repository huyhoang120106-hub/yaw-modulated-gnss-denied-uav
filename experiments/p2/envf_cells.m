function [conds, seeds, e_stop] = envf_cells()
%ENVF_CELLS Stage ENV-F diagnosis (analysis/staged/env/ENVF_criteria.md): why is the drag scale that kdall
%   learns with GNSS 2-3x the true one in turbulent wind? Replay (truth controller), heading held, 5 m/s,
%   60 s branch (the readings are at the loss). Bank on the same flight: kdall (nominal), kdtau (gust
%   correlation time = the truth turbulence's L / V; synthetic winds only), kdng (no gust state), kdg4
%   (gust intensity x 4).
conds = struct('wind', {}, 'speed', {}, 'model', {}, 'yaw', {}, 'horizon', {}, 'ctrl', {}, 'main', {}, 'bank', {});
H = 60;                             % [s] CHECK: branch length (readings at the loss)
syn = {'calm', 'steady2', 'steady5', 'dry02', 'dry05', 'dry10', 'vk05'};
for w = [syn, {'light'}]
    b = struct('wind', w{1}, 'speed', 5, 'model', 'base', 'yaw', 'Y0', 'horizon', H, 'ctrl', 'truth', ...
        'main', 'std', 'bank', {{'kdall', 'kdtau', 'kdng', 'kdg4'}});
    if strcmp(w{1}, 'light')
        b.bank = {'kdall', 'kdng', 'kdg4'};   % measured wind: no truth Taylor time constant
    end
    conds(end + 1) = b; %#ok<AGROW>
end
seeds = 92101:92108;                % dev seeds (diagnosis, N = 8 per cell)
e_stop = 1000;                      % [m] PLAN_ENV stop
end
