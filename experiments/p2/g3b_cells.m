function [conds, seeds, e_stop, cells, mains, core] = g3b_cells()
%G3B_CELLS Stage G3b (analysis/staged/env/G3b_criteria.md): closed loop, each estimator flies its own flight
%   (same seed, wind, vibration, truth drag law and path), heading held, 5 m/s, GNSS velocity in the stream.
%   Every estimator is set up as a PX4 user would (decisions.md 2026-11-14): the same drag calibration
%   (E1G_DRAGFIT) and the same accelerometer-noise awareness; only E1g measures the gust intensity.
%     cells   light (MoTUS), moderate (WFIP2) x per-seed truth drag law (tdb2a) + vibration 0.15 / 0.85 / 2.2
%     core    all six cells (the three vibration levels are core, user 2026-11-14)
%     mains   E0+ ('e0c'), kdall+ ('kdc'), khgm+ ('khgc' with its khc* components), E1g ('e1g')
cells = struct('wind', {}, 'speed', {}, 'model', {});
for m = {'vp015', 'vp085', 'vp220'}
    for w = {'light', 'moderate'}
        cells(end + 1) = struct('wind', w{1}, 'speed', 5, 'model', ['tdb2a+' m{1}]); %#ok<AGROW>
    end
end
core = 1:numel(cells);
mains = struct('name', {'e0c', 'kdc', 'khgc', 'e1g'}, ...
    'bank', {{'e0c'}, {'kdc'}, {'khc025', 'khc05', 'khc1', 'khc2', 'khc4', 'khgc'}, {'e1g'}});
H = 300;                            % [s] CHECK: branch after the loss (as G3); 1500 m at 5 m/s
conds = struct('wind', {}, 'speed', {}, 'model', {}, 'yaw', {}, 'horizon', {}, 'ctrl', {}, 'main', {}, ...
    'bank', {}, 'gv', {}, 'e1est', {}, 'e1cal', {});
for ic = 1:numel(cells)
    for im = 1:numel(mains)
        conds(end + 1) = struct('wind', cells(ic).wind, 'speed', cells(ic).speed, 'model', cells(ic).model, ...
            'yaw', 'Y0', 'horizon', H, 'ctrl', 'est', 'main', mains(im).name, 'bank', {mains(im).bank}, ...
            'gv', true, 'e1est', 'lag1', 'e1cal', true); %#ok<AGROW>
    end
end
seeds = 92133:92182;                % CHECK: N = 50; the withdrawn G3's seeds (no G3 result was ever read), the
                                    % only 50 dev seeds left (decisions.md 2026-11-14)
e_stop = 1000;                      % [m] PLAN_ENV stop
end
