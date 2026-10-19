function jobs = wpt2_jobs(t2)
%WPT2_JOBS Ordered WP-T2 jobs: the sigma_u 1.5 development runs and the fixed-heading
%   runs first (Parts 2 and 3), then the other development runs, then the fresh runs.
c = t2.t.cells;
yaw = find(abs([c.sigma] - t2.yaw_sigma) < 1e-12 & ismember({c.level}, t2.yaw_levels));
other = setdiff(1:numel(c), yaw);
jobs = struct('cell', {}, 'set', {});
for i = yaw
    jobs(end + 1) = struct('cell', i, 'set', 'dev'); %#ok<AGROW>
end
for i = yaw
    jobs(end + 1) = struct('cell', i, 'set', 'fixed'); %#ok<AGROW>
end
for i = other
    jobs(end + 1) = struct('cell', i, 'set', 'dev'); %#ok<AGROW>
end
for i = 1:numel(c)
    jobs(end + 1) = struct('cell', i, 'set', 'fresh'); %#ok<AGROW>
end
end
