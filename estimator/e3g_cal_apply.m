function [x, P, em] = e3g_cal_apply(x, P, em, cl)
%E3G_CAL_APPLY Stage S5, ticket T-Q: apply a drag calibration to an e3x flyer, as WPN_SIMULATE does for E1g (stage DR).
%   [x, P, em] = E3G_CAL_APPLY(x, P, em, cl): cl = E.cal of E3G_POST (E3_DRAGFIT_SM / E3_DRAGFIT). With cl.ok false nothing
%   changes. Otherwise the horizontal 2 x 2 blocks of em.dm become the calibrated form (per unit mass x em.m): 'Q' D1 = 0,
%   D2 = diag(c m); 'M' D1 = diag(c(:, 1) m), D2 = diag(c(:, 2) m); 'L' D1 = diag(c m), D2 = 0; the vertical entries and d0
%   are kept; em.D2 is set equal to em.dm.D2 (E3X_DYN checks it). The x, y drag-scale states restart at 1 with the
%   calibration's relative uncertainty, uncorrelated with the rest (P rows and columns cleared); the z scale is untouched.
%   Sensor-side data only.
if ~cl.ok
    return;
end
m = em.m;
switch cl.form
    case 'Q'
        D1 = zeros(2);
        D2 = diag(cl.c*m);
    case 'M'
        D1 = diag(cl.c(:, 1)*m);
        D2 = diag(cl.c(:, 2)*m);
    otherwise
        D1 = diag(cl.c*m);
        D2 = zeros(2);
end
em.dm.D1(1:2, 1:2) = D1;
em.dm.D2(1:2, 1:2) = D2;
em.D2 = em.dm.D2;
ix = em.ix;
sh = numel(ix.nq) - numel(ix.th);
ik = ix.kd(1:2);
x(ik + sh) = 1;
P(ik, :) = 0;
P(:, ik) = 0;
P(ik, ik) = diag(cl.sig_rel.^2);
end
