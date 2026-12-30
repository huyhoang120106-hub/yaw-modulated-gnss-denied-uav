function cal = e1g_dragfit_fem(U, PSI, A, ra, g)
%E1G_DRAGFIT_FEM Drag calibration of estimator E1i (stage O4, analysis/staged/env/O4_criteria.md): the
%   filter-error method of flight-vehicle system identification (Jategaonkar, Flight Vehicle System
%   Identification, AIAA 2006, ch. 5: maximum likelihood with process noise, the likelihood from a Kalman
%   filter's innovations). It replaces E1G_DRAGFIT's constant-wind assumption, the cause of its error tail
%   (O4_diag.md), by a time-varying wind. Same data as E1G_DRAGFIT: per GNSS fix j, U(:, j) GNSS velocity
%   (NED), PSI(j) heading, A(:, j) accelerometer block mean (body x, y); ra (2 x 1) the white-noise
%   variance of A (the filter's own estimate per sample / samples per block).
%   Model: states x = [w_N; w_E; b_x; b_y], wind random walk of intensity q [m^2/s^3] (estimated), bias
%   constant; A = -d(v) + b + noise, v = R(psi)' (u - w), per body axis; the noise is the accelerometer's
%   (ra) plus the GNSS velocity error g.gv_sig (per axis) mapped through the drag Jacobian
%     form 'L': d = c1 v;  'Q': d = c2 |v| v;  'M': d = c1 v + c2 |v| v (PX4 EKF2 MCOEF + BCOEF).
%   For each form in g.fem_forms the parameters (log c, log q) maximise the innovations log-likelihood
%   (FMINSEARCH from E1G_DRAGFIT's constant-wind fit); the form with the lowest AIC is kept. Uncertainty:
%   the inverse of the observed information (numerical Hessian of -log L); sig_rel = the relative std of
%   the drag at the data's rms air speed (L, Q: of c), floored at g.sig_floor_rel.
%   cal: as E1G_DRAGFIT (ok, form, c: 2 x 1, or 2 x 2 [linear, quadratic] for 'M', b, w, sig_rel, n) plus
%   q, aic (per form of 'LQM', NaN if not fitted), method 'fem'.
n = size(U, 2);
cal = struct('ok', false, 'form', '', 'c', [NaN; NaN], 'b', [NaN; NaN], 'w', [NaN; NaN], ...
    'sig_rel', [NaN; NaN], 'rmse_hold', [NaN, NaN], 'n', n, 'q', NaN, 'aic', [NaN, NaN, NaN], 'method', 'fem');
if n < g.n_min_cal
    return;
end
c0 = e1g_dragfit(U, PSI, A, g);     % constant-wind fit: the starting point
if ~c0.ok
    return;
end
if c0.form == 'L'
    cl = c0.c;
else
    vb = sqrt(mean(sum(air(U, PSI, c0.w).^2, 1)));
    cl = c0.c*max(vb, 1);           % linear equivalent at the data's rms air speed
end
vr = sqrt(mean(sum(air(U, PSI, c0.w).^2, 1)));   % rms air speed of the window (constant-wind fit)
vr = max(vr, 1);
o = optimset('Display', 'off', 'TolX', g.fem_tolx, 'TolFun', 1e-8, 'MaxFunEvals', g.fem_maxfev, ...
    'MaxIter', g.fem_maxfev);
best = Inf;
for f = g.fem_forms
    switch f
        case 'L'
            th0 = [log(cl); log(g.fem_q0)];
        case 'Q'
            th0 = [log(cl/vr); log(g.fem_q0)];
        case 'M'
            th0 = [log(cl/2); log(cl/(2*vr)); log(g.fem_q0)];
    end
    nll = @(th) -kfll(th, U, PSI, A, ra, f, g);
    th = fminsearch(nll, th0, o);
    J = nll(th);
    aic = 2*J + 2*numel(th);
    cal.aic(f == 'LQM') = aic;
    if isfinite(aic) && aic < best
        best = aic;
        cal.form = f;
        [~, xe] = kfll(th, U, PSI, A, ra, f, g);
        cal.w = xe(1:2);
        cal.b = xe(3:4);
        cal.q = exp(th(end));
        if f == 'M'
            cal.c = [exp(th(1:2)), exp(th(3:4))];
        else
            cal.c = exp(th(1:2));
        end
        Cv = obs_cov(nll, th, g.fem_h);
        if f == 'M'
            sr = zeros(2, 1);
            for a = 1:2
                d = [cal.c(a, 1)*vr, cal.c(a, 2)*vr^2];
                d = d/sum(d);                  % d log(drag) / d log(c1, c2) at vr
                ii = [a, a + 2];
                sr(a) = sqrt(max(d*Cv(ii, ii)*d.', 0));
            end
        else
            sr = sqrt(max(diag(Cv(1:2, 1:2)), 0));
        end
        cal.sig_rel = max(sr, g.sig_floor_rel);
    end
end
cal.ok = isfinite(best) && all(isfinite(cal.c(:))) && all(isfinite(cal.sig_rel));
end

function [ll, x] = kfll(th, U, PSI, A, ra, f, g)
% Innovations log-likelihood of the drag model with a random-walk wind (Kalman filter over the fixes).
c1 = zeros(2, 1);
c2 = zeros(2, 1);
switch f
    case 'L'
        c1 = exp(th(1:2));
    case 'Q'
        c2 = exp(th(1:2));
    case 'M'
        c1 = exp(th(1:2));
        c2 = exp(th(3:4));
end
q = exp(th(end));
n = size(U, 2);
x = zeros(4, 1);
P = diag([g.wmax^2, g.wmax^2, g.fem_b_sig0^2, g.fem_b_sig0^2]);
Rm = diag(ra);
ll = 0;
I4 = eye(4);
for j = 1:n
    if j > 1
        dtj = g.fem_dt;
        P(1:2, 1:2) = P(1:2, 1:2) + q*dtj*eye(2);
    end
    cp = cos(PSI(j));
    sp = sin(PSI(j));
    Rt = [cp, sp; -sp, cp];
    v = Rt*(U(:, j) - x(1:2));
    nv = max(norm(v), 1e-6);
    Jq = nv*eye(2) + v*v.'/nv;      % d(|v| v) / d v
    zp = -(c1.*v + c2.*(nv*v)) + x(3:4);
    Jd = diag(c1) + diag(c2)*Jq;    % d d / d v
    H = [Jd*Rt, eye(2)];            % d zp / d w = Jd R' (d v / d w = -R')
    r = A(:, j) - zp;
    S = H*P*H.' + Rm + g.gv_sig^2*(Jd*Jd.');   % + GNSS velocity error (d v / d u = R', orthogonal)
    K = P*H.'/S;
    x = x + K*r;
    P = (I4 - K*H)*P;
    P = (P + P.')/2;
    ll = ll - 0.5*(log(det(2*pi*S)) + r.'*(S\r));
end
if ~isfinite(ll)
    ll = -Inf;
end
end

function Cv = obs_cov(nll, th, h)
% Inverse of the observed information (central-difference Hessian of -log L); eigenvalues floored so
% that a flat direction gives a large, not a negative, variance.
np = numel(th);
Hs = zeros(np);
f0 = nll(th);
for i = 1:np
    ei = zeros(np, 1);
    ei(i) = h;
    Hs(i, i) = (nll(th + ei) - 2*f0 + nll(th - ei))/h^2;
    for j = i + 1:np
        ej = zeros(np, 1);
        ej(j) = h;
        Hs(i, j) = (nll(th + ei + ej) - nll(th + ei - ej) - nll(th - ei + ej) + nll(th - ei - ej))/(4*h^2);
        Hs(j, i) = Hs(i, j);
    end
end
[V, D] = eig((Hs + Hs.')/2);
d = max(diag(D), 1e-6);             % NUMERIC: floor of the information eigenvalues
Cv = V*diag(1./d)*V.';
end

function V = air(U, PSI, w)
% Body air velocity per fix for a constant wind w.
n = size(U, 2);
V = zeros(2, n);
for j = 1:n
    cp = cos(PSI(j));
    sp = sin(PSI(j));
    V(:, j) = [cp, sp; -sp, cp]*(U(:, j) - w);
end
end
