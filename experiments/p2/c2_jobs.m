function c2_jobs(part, nparts, set)
%C2_JOBS Stage C2 (analysis/staged/err/C2_criteria.md), worker part of nparts. set 'dev': seeds
%   92101-92140; 'confirm': 94001-94040. Per seed and class (light = MoTUS, moderate = WFIP2 Dryden)
%   four flights: std (S1 hover, S3 cruise leg, oracles O1-O3 on S1), kd (E0-kd: S1, S3), cons13 and
%   cons15 (E0-std with D2 x 1.3 / x 1.5: S1). Files results/p2/c2<set>_<est>_<class>_<seed>.mat.
switch set
    case 'dev'
        seeds = 92101:92140;
    case 'confirm'
        seeds = 94001:94040;
    otherwise
        error('c2_jobs:set', 'unknown set %s', set);
end
base = struct('W', [20 50], 'T_cal', 40, 'return_mode', 'none', 'T_settle', 10);   % as C1
J = {};
for cls = {'light', 'moderate'}
    for est = {'std', 'kd', 'cons13', 'cons15'}
        for sd = seeds
            J{end + 1} = {cls{1}, est{1}, sd}; %#ok<AGROW>
        end
    end
end
for j = part:nparts:numel(J)
    q = J{j};
    cfg = base;
    switch q{2}
        case 'std'
            cfg.strategies = {'S1', 'S3'};
            cfg.oracles = true;
        case 'kd'
            cfg.strategies = {'S1', 'S3'};
            cfg.oracles = false;
            cfg.variant = 'kd';
        otherwise
            cfg.strategies = {'S1'};
            cfg.oracles = false;
            cfg.variant = q{2};
    end
    p2_run(1, 1, ['c2' set '_' q{2}], q{1}, q{3}, cfg);
end
end
