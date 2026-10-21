function jobs = wpt3_jobs(t3, stage, est)
%WPT3_JOBS WP-T3 jobs. stage 'p1': the Part 1 runs (G1, G2 at sigma_u 1.5).
%   stage 'p2' with est: the development reruns needed for est (A1h: the G1 and G2
%   cells; A1: none, the WP-T2 runs hold A1), then the fresh runs of every cell.
c = t3.t2.t.cells;
jobs = struct('cell', {}, 'set', {}, 'est', {});
if strcmp(stage, 'p1')
    for i = find(ismember({c.level}, t3.p1_run_levels) & abs([c.sigma] - t3.p1_sigma) < 1e-12)
        jobs(end + 1) = struct('cell', i, 'set', 'p1', 'est', ''); %#ok<AGROW>
    end
    return;
end
if strcmp(est, 'A1h')
    for i = find(~strcmp({c.level}, 'G0'))
        jobs(end + 1) = struct('cell', i, 'set', 'dev', 'est', est); %#ok<AGROW>
    end
end
for i = 1:numel(c)
    jobs(end + 1) = struct('cell', i, 'set', 'fresh', 'est', est); %#ok<AGROW>
end
end
