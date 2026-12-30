function cal = e3_dragfit(U, RB, A, g, W)
%E3_DRAGFIT Stage S5, ticket T-C (S5_design.md Section 7 C): E1G_DRAGFIT in 3D. U is 3 x n (GNSS velocity, NED) and
%   RB 3 x 3 x n (the filter's R_hat at each fix, body -> NED) replace U (2 x n) and PSI: the body x, y air velocity is
%   v = R_hat(1:2, 1:2)' (u(1:2) - w) + R_hat(3, 1:2)' u(3) (vertical wind taken as 0 in the fit). With RB = Rz(psi) and
%   U(3, :) = 0 it equals E1G_DRAGFIT.
%   The |v| of the quadratic regressor is the 3D body airspeed norm sqrt(v' v + vz^2), vz = R_hat(:, 3)' (u - [w; 0]): the law
%   E3X_DRAG flies with (decision of the director 2026-12-13; vertical wind 0; vz = 0 in the 2D parity case). W (optional) stays the horizontal wind per fix (2 x n). Form choice, holdout and
%   sig_rel are unchanged. Original description (2D): Drag calibration of estimator E1g (stage DR, analysis/staged/env/DR_criteria.md): a batch
%   least-squares fit on GNSS-phase data with heading / speed changes (as on real logs, PLAN_v4 4c), not a
%   filter. Per GNSS fix j: U(:, j) GNSS velocity (NED), RB(:, :, j) R_hat, A(:, j) accelerometer block mean
%   (body x, y). Model, per body axis i, with a constant mean wind w (NED) and accelerometer bias b:
%     A_i = -c_i h_i(v) + b_i,  v = R(psi)' (u - w),  h = v (form 'L', linear) or |v| v (form 'Q')
%   c = drag per unit mass. Form 'M' (stage O4, the mixed law of PX4 EKF2: momentum drag EKF2_MCOEF,
%   linear, plus ballistic drag EKF2_BCOEF_X / Y, quadratic): A_i = -(c_i1 v_i + c_i2 |v| v_i) + b_i,
%   c (2 x 2) = [linear, quadratic]; offered only when g.forms contains 'M' (default 'LQ'). For a given w the (c_i, b_i) are linear least squares; w is found by a grid
%   over |w_N|, |w_E| <= g.wmax (step g.wstep) then FMINSEARCH. Form choice (one identifiable effective
%   form, B2a): the data are cut into alternating chunks of g.chunk fixes (sets a / b); each form is fitted
%   on one set and its RMSE taken on the other (both ways); the form with the lower mean holdout RMSE is
%   kept and fitted on all data. Uncertainty: sig_rel_i = max(|c_ia - c_ib| / (2 c_i), g.sig_floor_rel).
%   cal: ok, form, c (2 x 1), b, w, sig_rel, rmse_hold ([L, Q]), n.
%   W (optional, stage NM, the user 2026-11-24): the wind per fix (2 x n, NED), the filter's own estimate. The
%   fit, the holdout and the form choice then use it instead of a free constant wind (no wind search): the law is
%   fitted and chosen as the filter will use it, with its own wind. cal.w is then the mean of W.
%   A free constant wind lets the quadratic form mimic a linear law with an unphysical wind (NM_pilot.txt).
if nargin < 5
    W = [];
end
n = size(U, 2);
cal = struct('ok', false, 'form', '', 'c', [NaN; NaN], 'b', [NaN; NaN], 'w', [NaN; NaN], ...
    'sig_rel', [NaN; NaN], 'rmse_hold', [NaN, NaN], 'n', n);
if n < g.n_min_cal
    return;
end
ia = mod(floor((0:n - 1)/g.chunk), 2) == 0;
ib = ~ia;
forms = 'LQ';
if isfield(g, 'forms') && ~isempty(g.forms)
    forms = g.forms;                % stage G3d: A2 calibrates the linear form only
end
rh = NaN(1, numel(forms));
cs = cell(2, numel(forms));
for q = 1:numel(forms)
    if isempty(W)
        [ca, ba, wa] = fitw(U(:, ia), RB(:, :, ia), A(:, ia), forms(q), g);
        [cb, bb, wb] = fitw(U(:, ib), RB(:, :, ib), A(:, ib), forms(q), g);
    else
        wa = W(:, ib);              % the holdout set's own winds (the filter's, per fix)
        wb = W(:, ia);
        [~, ca, ba] = cost(W(:, ia), U(:, ia), RB(:, :, ia), A(:, ia), forms(q));
        [~, cb, bb] = cost(W(:, ib), U(:, ib), RB(:, :, ib), A(:, ib), forms(q));
    end
    ra = resid(U(:, ib), RB(:, :, ib), A(:, ib), forms(q), wa, ca, ba);
    rb = resid(U(:, ia), RB(:, :, ia), A(:, ia), forms(q), wb, cb, bb);
    rh(q) = sqrt((sum(ra(:).^2) + sum(rb(:).^2))/numel([ra(:); rb(:)]));
    if forms(q) == 'M' && (any(ca(:) < 0) || any(cb(:) < 0))
        rh(q) = Inf;                % stage O4: a mixed fit with a negative part is not physical (not chosen)
    end
    cs{1, q} = ca;
    cs{2, q} = cb;
end
cal.rmse_hold = rh;
[~, q] = min(rh);
cal.form = forms(q);
if isempty(W)
    [c, b, w] = fitw(U, RB, A, cal.form, g);
else
    [~, c, b] = cost(W, U, RB, A, cal.form);
    w = mean(W, 2);
end
if any(~isfinite(c(:))) || any(sum(c, 2) <= 0) || any(c(:) < 0)
    return;
end
cal.c = c;
cal.b = b;
cal.w = w;
if cal.form == 'M'
    % stage O4: halves compared through the drag at the data's rms air speed (per axis)
    Vr = sqrt(mean(sum(hfun(U, RB, w, 'L').^2, 1)));
    dd = @(cc) cc(:, 1)*Vr + cc(:, 2)*Vr^2;
    cal.sig_rel = max(abs(dd(cs{1, q}) - dd(cs{2, q}))./(2*dd(c)), g.sig_floor_rel);
else
    cal.sig_rel = max(abs(cs{1, q} - cs{2, q})./(2*c), g.sig_floor_rel);
end
cal.ok = true;
end

function [c, b, w] = fitw(U, RB, A, form, g)
% Grid over the wind, then FMINSEARCH from the best grid point.
gv = -g.wmax:g.wstep:g.wmax;
best = Inf;
w0 = [0; 0];
for wn = gv
    for we = gv
        J = cost([wn; we], U, RB, A, form);
        if J < best
            best = J;
            w0 = [wn; we];
        end
    end
end
o = optimset('Display', 'off', 'TolX', g.wtol, 'TolFun', 1e-12, 'MaxFunEvals', g.maxfev);
w = fminsearch(@(x) cost(x, U, RB, A, form), w0, o);
[~, c, b] = cost(w, U, RB, A, form);
end

function [J, c, b] = cost(w, U, RB, A, form)
% Sum of squared residuals for a wind w, with the per-axis (c, b) least squares (form 'M': c 2 x 2).
H = hfun(U, RB, w, form);
if form == 'M'
    H2 = hfun2(U, RB, w);
    c = zeros(2, 2);
else
    c = zeros(2, 1);
end
b = zeros(2, 1);
J = 0;
for i = 1:2
    if form == 'M'
        X = [-H(i, :).', -H2(i, :).', ones(size(H, 2), 1)];
        p = X\A(i, :).';
        c(i, :) = p(1:2).';
    else
        X = [-H(i, :).', ones(size(H, 2), 1)];
        p = X\A(i, :).';
        c(i) = p(1);
    end
    b(i) = p(end);
    r = A(i, :).' - X*p;
    J = J + sum(r.^2);
end
end

function r = resid(U, RB, A, form, w, c, b)
% Holdout residuals: wind, drag coefficients and bias all from the other set.
H = hfun(U, RB, w, form);
if form == 'M'
    r = A - (-c(:, 1).*H - c(:, 2).*hfun2(U, RB, w) + b);
else
    r = A - (-c.*H + b);
end
end

function H = hfun(U, RB, w, form)
n = size(U, 2);
H = zeros(2, n);
for j = 1:n
    Rj = RB(:, :, j);
    v = Rj(1:2, 1:2).'*(U(1:2, j) - w(:, min(j, size(w, 2)))) + Rj(3, 1:2).'*U(3, j);   % w: one constant wind, or one per fix
    vz = Rj(1:2, 3).'*(U(1:2, j) - w(:, min(j, size(w, 2)))) + Rj(3, 3)*U(3, j);   % body z airspeed (vertical wind 0)
    if form == 'Q'
        H(:, j) = sqrt(v.'*v + vz^2)*v;     % |v| = the 3D body airspeed norm, as E3X_DRAG
    elseif form == 'M'
        H(:, j) = v;                % linear part; the quadratic part from HFUN2
    else
        H(:, j) = v;
    end
end
end

function H2 = hfun2(U, RB, w)
% Quadratic regressor |v| v (form 'M').
H2 = hfun(U, RB, w, 'Q');
end
