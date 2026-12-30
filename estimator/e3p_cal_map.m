function [bcoef, mcoef, used] = e3p_cal_map(cal, bcoef0, mcoef0, em)
%E3P_CAL_MAP Drag calibration (E3_DRAGFIT output) -> PX4 drag coefficients of e3p (E0P_spec.md Section 6; director 2026-12-13).
%   cal.c is the drag per unit mass (1/m for the quadratic part, 1/s for the linear part): PX4's quadratic term is
%   0.5 rho / BCOEF |v| v, so BCOEF = 0.5 rho / c (kg/m^2); the linear term is MCOEF (1/s, one value for both axes: the mean).
%   Form 'Q': BCOEF = 0.5 rho / c, MCOEF = 0; 'M': both (c(:, 1) linear, c(:, 2) quadratic); 'L': MCOEF = mean(c), BCOEF = 0 (no bluff-body term;
%   PX4 drops an axis with BCOEF <= 1). A quadratic part c <= 0 gives BCOEF = 0. With cal empty or cal.ok false the nominal-law values
%   bcoef0, mcoef0 are returned and used = 0; used = 1 when the calibration's values are taken.
bcoef = bcoef0;
mcoef = mcoef0;
used = 0;
if isempty(cal) || ~cal.ok
    return;
end
used = 1;
switch cal.form
    case 'Q'
        cq = cal.c(:);
        mcoef = 0;
    case 'M'
        cq = cal.c(:, 2);
        mcoef = mean(cal.c(:, 1));
    otherwise
        cq = zeros(2, 1);
        mcoef = mean(cal.c(:));
end
bcoef = zeros(2, 1);
pos = cq > 0;
bcoef(pos) = 0.5*em.rho./cq(pos);
end
