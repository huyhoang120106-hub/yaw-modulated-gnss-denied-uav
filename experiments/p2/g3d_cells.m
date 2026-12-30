function [conds, seeds, e_stop, cells, mains, core] = g3d_cells()
%G3D_CELLS Stage G3d (analysis/staged/env/G3d_criteria.md): closed loop, each estimator flies its own flight
%   (same seed, wind, vibration, truth drag law and path), heading held, 5 m/s. Each competitor as its source
%   defines it (user 2026-11-14): E0 as the PX4 manual (drag calibrated from a log; noise / gust defaults);
%   A2 as Abeywardena 2013 / Leishman 2014 (linear drag calibrated offline, constant, no wind); kdall as
%   Khaghani & Skaloud 2018 (drag parameters constant states from the identified prior, 10 % 1 sigma, free,
%   no bound); E1g, the user's. Ablation E0+noise (E0 + E1g's noise awareness), reported only.
%     cells   light (MoTUS), moderate (WFIP2) x per-seed truth drag law (tdb2a) + vibration 0.15 / 0.85 / 2.2
%     core    all six cells
cells = struct('wind', {}, 'speed', {}, 'model', {});
for m = {'vp015', 'vp085', 'vp220'}
    for w = {'light', 'moderate'}
        cells(end + 1) = struct('wind', w{1}, 'speed', 5, 'model', ['tdb2a+' m{1}]); %#ok<AGROW>
    end
end
core = 1:numel(cells);
mains = struct('name', {'e0p', 'linc', 'kdv', 'e1g', 'e0c'}, ...
    'bank', {{'e0p'}, {'linc'}, {'kdv'}, {'e1g'}, {'e0c'}});
H = 300;                            % [s] CHECK: branch after the loss (as G3 / G3b)
conds = struct('wind', {}, 'speed', {}, 'model', {}, 'yaw', {}, 'horizon', {}, 'ctrl', {}, 'main', {}, ...
    'bank', {}, 'gv', {}, 'e1est', {}, 'e1cal', {});
for ic = 1:numel(cells)
    for im = 1:numel(mains)
        conds(end + 1) = struct('wind', cells(ic).wind, 'speed', cells(ic).speed, 'model', cells(ic).model, ...
            'yaw', 'Y0', 'horizon', H, 'ctrl', 'est', 'main', mains(im).name, 'bank', {mains(im).bank}, ...
            'gv', true, 'e1est', 'lag1', 'e1cal', true); %#ok<AGROW>
    end
end
seeds = 92133:92182;                % CHECK: N = 50; the seeds of the withdrawn G3 / G3b / G3c (no result read)
e_stop = 1000;                      % [m] PLAN_ENV stop
end
