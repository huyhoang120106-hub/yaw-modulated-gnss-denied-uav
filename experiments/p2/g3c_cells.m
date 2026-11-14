function [conds, seeds, e_stop, cells, mains, core] = g3c_cells()
%G3C_CELLS Stage G3c (analysis/staged/env/G3c_criteria.md): closed loop, each estimator flies its own flight
%   (same seed, wind, vibration, truth drag law and path), heading held, 5 m/s. The competitors exactly as
%   they are used in practice (user 2026-11-14): E0 as the PX4 manual says (drag calibrated from a log, noise
%   and gust parameters at defaults), kdall (drag scale learned in flight, as published), khgm (gust model
%   chosen by likelihood); E1g complete (calibration, noise awareness, measured gust model); plus the
%   ablation E0 + noise awareness (reported only).
%     cells   light (MoTUS), moderate (WFIP2) x per-seed truth drag law (tdb2a) + vibration 0.15 / 0.85 / 2.2
%     core    all six cells
cells = struct('wind', {}, 'speed', {}, 'model', {});
for m = {'vp015', 'vp085', 'vp220'}
    for w = {'light', 'moderate'}
        cells(end + 1) = struct('wind', w{1}, 'speed', 5, 'model', ['tdb2a+' m{1}]); %#ok<AGROW>
    end
end
core = 1:numel(cells);
mains = struct('name', {'e0p', 'kdall', 'khgm', 'e1g', 'e0c'}, ...
    'bank', {{'e0p'}, {}, {'khg025', 'khg05', 'khg1', 'khg2', 'khg4', 'khgm'}, {'e1g'}, {'e0c'}});
% e0p: E0 as the PX4 manual says (drag calibrated from a log; noise and gust parameters at defaults);
% kdall as published; khgm as designed; e1g complete; e0c = E0 + E1g's noise awareness (ablation, reported
% only: it separates the gain of the noise awareness from that of the gust measurement)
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
seeds = 92133:92182;                % CHECK: N = 50; the seeds of the withdrawn G3 / G3b (no result read)
e_stop = 1000;                      % [m] PLAN_ENV stop
end
