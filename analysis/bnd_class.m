function [cls, base] = bnd_class(s, feas, b)
%BND_CLASS Class of a WP1 mechanism under the criterion of analysis/decision_criterion.md.
%   [cls, base] = BND_CLASS(s, feas, b), s from BND_SUMMARY (s.metric = larger
%   and smaller principal tilt std at t_loss + b.T_metric), feas from
%   BND_NOMINAL. base is the class from the CRB alone:
%     STRONG  larger <= b.class.strong
%     USEFUL  larger <= b.class.useful, or smaller <= b.class.strong
%     WEAK    otherwise
%   cls is base, except that an infeasible mechanism cannot be STRONG: it
%   becomes USEFUL (base still says STRONG).
mx = s.metric(1);
mn = s.metric(2);
if mx <= b.class.strong
    base = 'STRONG';
elseif mx <= b.class.useful || mn <= b.class.strong
    base = 'USEFUL';
else
    base = 'WEAK';
end
cls = base;
if strcmp(base, 'STRONG') && ~feas.ok
    cls = 'USEFUL';
end
end
