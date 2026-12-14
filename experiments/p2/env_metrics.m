function m = env_metrics(e, eps_m, d_grid, e_stop)
%ENV_METRICS Stage ENV metrics of one branch (analysis/PLAN_ENV.md, Section 3).
%   m = ENV_METRICS(e, eps_m, d_grid, e_stop): e the branch log o.env (t, d, e: rows E0 then the
%   bank, NaN once a member is beyond e_stop); eps_m the thresholds [m]; d_grid the distances [m] of
%   the deviation curve; e_stop [m] the run's member stop (Inf if none).
%     m.D (rows x numel(eps_m)): safe distance D_eps, the distance flown since the loss at the first
%       logged deviation above eps (linear interpolation between the 1 Hz samples, from d = 0 and
%       e = 0 at the loss); m.cens true where the deviation never exceeded eps (D = distance at the
%       end of the branch, a lower bound).
%     m.curve (rows x numel(d_grid)): deviation at d_grid (linear interpolation); Inf beyond the
%       first value above e_stop (the member was no longer flown, or the branch ended with all
%       members beyond it), NaN beyond the branch end otherwise.
nr = size(e.e, 1);
d = [0, e.d];
E = [zeros(nr, 1), e.e];
m.D = NaN(nr, numel(eps_m));
m.cens = false(nr, numel(eps_m));
m.curve = NaN(nr, numel(d_grid));
for i = 1:nr
    ei = E(i, :);
    jn = find(isnan(ei), 1);
    last = numel(ei);
    if ~isempty(jn)
        last = jn - 1;      % frozen beyond e_stop: the last logged value is the first above it
    end
    for q = 1:numel(eps_m)
        j = find(ei(1:last) > eps_m(q), 1);
        if isempty(j)
            m.D(i, q) = d(last);
            m.cens(i, q) = true;
        else
            m.D(i, q) = d(j - 1) + (eps_m(q) - ei(j - 1))/(ei(j) - ei(j - 1))*(d(j) - d(j - 1));
        end
    end
    k = d_grid <= d(last);
    m.curve(i, k) = interp1(d(1:last), ei(1:last), d_grid(k));
    if ~isempty(jn) || ei(last) > e_stop
        m.curve(i, d_grid > d(last)) = Inf;
    end
end
end
