function c1_jobs(part, nparts, set)
%C1_JOBS Stage C1 (analysis/staged/err/C1_criteria.md): return - recalibrate - re-enter, factorial
%   {sweep: none / S2R} x {E0-std / E0-kd} + S2 / S2H mechanism arms + oracles, worker part of
%   nparts. set 'dev': seeds 92101-92140; 'confirm': seeds 94001-94040 (calibration range). Per
%   seed and class (light = MoTUS, moderate = WFIP2 Dryden) two flights: std (S1 S2 S2H S2R +
%   O1-O3 on S1) and kd (S1 S2R). Files results/p2/c1<set>_<std|kd>_<class>_<seed>.mat.
switch set
    case 'dev'
        seeds = 92101:92140;
    case 'confirm'
        seeds = 94001:94040;
    otherwise
        error('c1_jobs:set', 'unknown set %s', set);
end
base = struct('W', [20 50], 'T_cal', 40, 'return_mode', 'none', 'T_settle', 10);   % NUMERIC T_settle (criteria)
J = {};
for cls = {'light', 'moderate'}
    for est = {'std', 'kd'}
        for sd = seeds
            J{end + 1} = {cls{1}, est{1}, sd}; %#ok<AGROW>
        end
    end
end
for j = part:nparts:numel(J)
    q = J{j};
    cfg = base;
    if strcmp(q{2}, 'std')
        cfg.strategies = {'S1', 'S2', 'S2H', 'S2R'};
        cfg.oracles = true;
    else
        cfg.strategies = {'S1', 'S2R'};
        cfg.oracles = false;
        cfg.variant = 'kd';
    end
    p2_run(1, 1, ['c1' set '_' q{2}], q{1}, q{3}, cfg);
end
end
