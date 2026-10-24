function jobs = wps_jobs(s, stage, chosen)
%WPS_JOBS The WP-S jobs of one stage (run by WPS_RUN over parallel workers).
%   jobs = WPS_JOBS(s, 'A'): Part A, one job per IMU level (all policies, E0 and A1).
%   jobs = WPS_JOBS(s, 'B', chosen): Part B, level x disturbance, policies P1 and
%   chosen.best_b, estimators E0, E0on, A1, A1on.
%   jobs = WPS_JOBS(s, 'C', chosen): Part C, the 9 cells x {dev, fresh}, policy
%   chosen.best, estimators E0 and A1.
%   jobs = WPS_JOBS(s, 'E', chosen): Part E, one job per level, policy chosen.best
%   (trunk) and its landing variants at t_loss + s.land_after, E0 and A1.
%   Fields: stage, level, sigma, cell (name), set, delta, pols (names), ests (names),
%   seeds, trunk (the policy the shared part flies).
jobs = struct('stage', {}, 'level', {}, 'sigma', {}, 'cell', {}, 'set', {}, 'delta', {}, ...
    'pols', {}, 'ests', {}, 'seeds', {}, 'trunk', {});
pall = wps_policies(s);
switch stage
    case 'A'
        for l = 1:numel(s.levels)
            jobs(end + 1) = job('A', s.levels{l}, s.sigma, sprintf('%s_su%03d', s.levels{l}, round(100*s.sigma)), ...
                'A', 0, {pall.name}, {'E0', 'A1'}, s.seeds); %#ok<AGROW>
        end
    case 'B'
        for l = 1:numel(s.levels)
            for d = s.mag_delta
                jobs(end + 1) = job('B', s.levels{l}, s.sigma, sprintf('%s_su%03d', s.levels{l}, round(100*s.sigma)), ...
                    sprintf('d%03d', round(100*d*180/pi)), d, {'P1', chosen.best_b}, s.b_names, s.seeds); %#ok<AGROW>
            end
        end
    case 'C'
        sets = {'dev', 'fresh'};
        seeds = {s.dev_seeds, s.fresh_seeds};
        for k = 1:2
            for i = 1:numel(s.t.cells)
                c = s.t.cells(i);
                jobs(end + 1) = job('C', c.level, c.sigma, c.name, sets{k}, 0, {chosen.best}, {'E0', 'A1'}, seeds{k}); %#ok<AGROW>
            end
        end
    case 'E'
        pl = [{chosen.best}, arrayfun(@(a) sprintf('%s_L%d', chosen.best, a), s.land_after, 'UniformOutput', false)];
        for l = 1:numel(s.levels)
            j = job('E', s.levels{l}, s.sigma, sprintf('%s_su%03d', s.levels{l}, round(100*s.sigma)), ...
                'E', 0, pl, {'E0', 'A1'}, s.seeds);
            j.trunk = chosen.best;
            jobs(end + 1) = j; %#ok<AGROW>
        end
    otherwise
        error('wps_jobs:stage', 'Unknown stage ''%s''.', stage);
end
end

function j = job(stage, level, sigma, cell, set, delta, pols, ests, seeds)
j = struct('stage', stage, 'level', level, 'sigma', sigma, 'cell', cell, 'set', set, 'delta', delta, ...
    'pols', {pols}, 'ests', {ests}, 'seeds', seeds, 'trunk', 'P0');
end
