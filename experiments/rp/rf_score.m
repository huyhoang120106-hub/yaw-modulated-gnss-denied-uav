function x = rf_score(o, kc, dt, r, name)
%RF_SCORE Errors and stop rule of one filter over one outage. kc = the step of the last GNSS epoch it had.
%   e: horizontal distance to the logged GNSS position. nees40, logdet40: of the filter's OWN position covariance, nothing added for the reference.
%   stop, lost for each corridor width r.W: the S8 rule, stop when scale x own 95 % radius reaches W/2; lost = the error passed W/2 before the stop.
h = sqrt(sum(o.e.^2, 1));
pre = o.k <= kc & isfinite(h);
s = sort(h(pre));
if isempty(s) || ~all(all(isfinite(o.Ppp(:, o.k <= kc))))
    x.pre95 = NaN;                          % the filter broke down before the cut: V3 is not met (rf_eval.py drops the outage for every filter)
else
    x.pre95 = s(ceil(0.95*numel(s)));
end
x.gnss_after = o.n_after;
x.err = NaN(1, numel(r.t_err));
x.nees40 = NaN;
x.logdet40 = NaN;
for i = 1:numel(r.t_err)
    j = find(o.k == kc + round(r.t_err(i)/dt), 1);
    if ~isempty(j)
        x.err(i) = h(j);
        if r.t_err(i) == 40
            P = [o.Ppp(1, j), o.Ppp(2, j); o.Ppp(2, j), o.Ppp(3, j)];
            x.nees40 = o.e(:, j).'*(P\o.e(:, j));
            x.logdet40 = log(det(P));
        end
    end
end
post = find(o.k > kc & o.k <= kc + round(r.t_err(end)/dt));
tr = (o.Ppp(1, post) + o.Ppp(3, post))/2;
rad = sqrt(r.chi2*(tr + sqrt((o.Ppp(1, post) - o.Ppp(3, post)).^2/4 + o.Ppp(2, post).^2)));      % larger eigenvalue
x.stop = zeros(1, numel(r.W));
x.lost = zeros(1, numel(r.W));
for i = 1:numel(r.W)
    j = find(~(r.scale.(name)(i)*rad < r.W(i)/2), 1);
    if isempty(j)
        j = numel(post);
    end
    x.stop(i) = (o.k(post(j)) - kc)*dt;
    x.lost(i) = double(any(~(h(post(1:j)) < r.W(i)/2)));
end
end
