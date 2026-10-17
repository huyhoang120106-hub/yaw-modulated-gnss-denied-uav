function [cls, base] = wp1b_class(pos60, feas, w)
%WP1B_CLASS Class of a WP1b case (decision_criterion_wp1b.md).
%   [cls, base] = WP1B_CLASS(pos60, feas, w): pos60 the horizontal position PCRB at
%   t_loss + w.T_class [m]. base from the PCRB alone: STRONG <= w.class.strong,
%   USEFUL <= w.class.useful, WEAK otherwise. An infeasible case cannot be STRONG:
%   cls is then USEFUL (base still says STRONG).
if pos60 <= w.class.strong
    base = 'STRONG';
elseif pos60 <= w.class.useful
    base = 'USEFUL';
else
    base = 'WEAK';
end
cls = base;
if strcmp(base, 'STRONG') && ~feas.ok
    cls = 'USEFUL';
end
end
