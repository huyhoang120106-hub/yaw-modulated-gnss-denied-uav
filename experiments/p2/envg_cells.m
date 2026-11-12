function [conds, seeds, e_stop, fac, mains] = envg_cells()
%ENVG_CELLS Stage ENV-G pilot (analysis/staged/env/ENVG_criteria.md, revision 1): drag scale held at the
%   airframe value, gust intensity chosen from the GNSS phase (khgm), in CLOSED LOOP against kdall and E0.
%   Every estimator flies its own flight (same seed, wind and path): heading held, 5 m/s, 300 s branch.
%     E0 flying     main 'std',   passive kdall
%     kdall flying  main 'kdall', passive E0 ('stdp')
%     khgm flying   main 'khgm',  its components khg025 ... khg4 (E0 with the gust intensity x fac,
%                   drag scale held); the main filter E0 is passive
conds = struct('wind', {}, 'speed', {}, 'model', {}, 'yaw', {}, 'horizon', {}, 'ctrl', {}, 'main', {}, 'bank', {});
H = 300;                            % [s] CHECK: branch length (as ENV-D / ENV-E)
fac = [0.25 0.5 1 2 4];             % [-] CHECK: gust-intensity factors of the khg* components (as ENV1c)
mains = {'std', 'kdall', 'khgm'};
banks = {{'kdall'}, {'stdp'}, {'khg025', 'khg05', 'khg1', 'khg2', 'khg4', 'khgm'}};
for w = {'calm', 'steady5', 'dry05', 'dry10', 'vk05', 'light', 'moderate'}
    for im = 1:numel(mains)
        conds(end + 1) = struct('wind', w{1}, 'speed', 5, 'model', 'base', 'yaw', 'Y0', 'horizon', H, ...
            'ctrl', 'est', 'main', mains{im}, 'bank', {banks{im}}); %#ok<AGROW>
    end
end
seeds = 92101:92108;                % dev seeds (pilot, N = 8 per cell)
e_stop = 1000;                      % [m] PLAN_ENV stop
end
