function cal = e1g_dragfit_sm(U, PSI, A, g, law, Tspan, w0, sa)
%E1G_DRAGFIT_SM Drag calibration over the whole series with a time-varying wind (stage DS, analysis/staged/env/
%   DS_criteria.md; the user 2026-12-01: "do bang ca chuoi so online"). Same data as E1G_DRAGFIT: per GNSS fix j,
%   U(:, j) GNSS velocity (NED), PSI(j) heading, A(:, j) accelerometer block mean (body x, y). Model per body axis i:
%     A_i = -(c_i1 v_i + c_i2 |v| v_i) + b_i,   v = R(psi)' (u - w(t)),
%   form 'L' (c_i2 = 0), 'Q' (c_i1 = 0) or 'M' (both), coefficients kept positive (fitted as logs). The wind w(t) is
%   an unknown per block of g.sm_blk seconds, held together by its own law (E2's sigma, T, q: the change over one
%   block has variance 2 sig^2 (1 - exp(-blk / T)) + q^2 blk). No filter wind is used (DM_criteria.md: the filter's
%   wind, estimated with the old drag model, made the fit circular). Levenberg-Marquardt with the analytic Jacobian.
%   Form choice and uncertainty as E1G_DRAGFIT: alternating chunks of g.chunk fixes; each form fitted on one set and
%   its RMSE taken on the other (held-out fixes use the smoothed wind of their block), both ways; the lower mean
%   holdout RMSE wins and is fitted on all data; sig_rel_i = max(|c_ia - c_ib| / (2 c_i), g.sig_floor_rel) on the
%   effective coefficient at g.sm_vref m/s. law: struct(sig, T, q). Tspan [s]: the fixes' times (1 x n), or a scalar
%   time span over which they are taken as evenly spread. w0 (2 x 1): the
%   starting value of the wind (the solver's start only; the fit does not use it otherwise). sa [m/s^2]: the white
%   scatter of one accelerometer sample about the model (the filter's own noise estimate, E1G_PRE), which weighs the
%   data against the wind's smoothness.
%   cal: ok, form, c (2 x 1, or 2 x 2 [linear, quadratic] for 'M'), b, w (mean wind), sig_rel, rmse_hold, n,
%   sig_b (stage BR: |b_a - b_b| / 2 per axis, the offset's two-half spread, as sig_rel's for the drag).
%   Stage CF options (analysis/staged/env/CF_criteria.md; off by default, the fit as before):
%     g.sm_starts  drag start multipliers (default 1): every fit is run from each, the lowest cost kept;
%     g.sm_sig_ls  true: sig_rel also floored at the least-squares standard error of the effective coefficient;
%     g.sm_sig_ac  true: that standard error first inflated for the residuals' own correlation in time (gusts held as
%                  noise last several fixes): per axis, x sqrt((1 + r1) / (1 - r1)), r1 the lag-1 autocorrelation of
%                  the final fit's accelerometer residuals (an AR(1) effective sample size), r1 clipped to
%                  [0, g.sm_ac_max];
%     g.sm_prof    a grid of common drag-scale multipliers: the profile cost (wind and offset re-fitted at each
%                  scale, drag held) is computed about the chosen fit; if its minimum is lower, the fit restarts
%                  there; sig_rel is floored at the half-width of the profile interval {cost - min <= g.sm_prof_q
%                  x the residual variance} divided by g.sm_prof_z. cal.prof = [grid; cost] (logged).
n = size(U, 2);
cal = struct('ok', false, 'form', '', 'c', [NaN; NaN], 'b', [NaN; NaN], 'w', [NaN; NaN], ...
    'sig_rel', [NaN; NaN], 'rmse_hold', [NaN, NaN, NaN], 'n', n, 'sig_b', [NaN; NaN], 'prof', [], 'sig_ls', [NaN; NaN], ...
    'ac', [NaN; NaN], 'cost', NaN);
if n < g.n_min_cal || isempty(law) || ~all(isfinite([law.sig, law.T, law.q]))
    return;
end
if nargin < 7 || any(~isfinite(w0))
    w0 = [0; 0];
end
if nargin < 8 || any(~isfinite(sa(:))) || any(sa(:) <= 0)
    return;
end
sa = sa(:).*ones(2, 1);             % per body axis (a scalar applies to both)
if numel(Tspan) == n
    tt = Tspan(:).' - Tspan(1);     % the fixes' own times (review: dropped blocks must not shift the wind blocks)
else
    tt = linspace(0, Tspan, n);
end
blk = min(floor(tt/g.sm_blk) + 1, floor(tt(end)/g.sm_blk) + 1);
K = max(blk);
sw = sqrt(2*law.sig^2*(1 - exp(-g.sm_blk/law.T)) + law.q^2*g.sm_blk);
sw = max(sw, g.sig_floor);
ia = mod(floor((0:n - 1)/g.chunk), 2) == 0;
forms = 'LQM';
rh = NaN(1, 3);
ce = NaN(2, 2, 3);
be = NaN(2, 2, 3);                  % stage BR: the accelerometer offset b of each half
o = cfopts(g);
for q = 1:3
    [tha, ra_fit] = fitsm(U, PSI, A, blk, K, forms(q), sw, ia, g, w0, sa);
    [thb, rb_fit] = fitsm(U, PSI, A, blk, K, forms(q), sw, ~ia, g, w0, sa);
    ra = rmsout(tha, U, PSI, A, blk, K, forms(q), ~ia, g.sm_eps);
    rb = rmsout(thb, U, PSI, A, blk, K, forms(q), ia, g.sm_eps);
    rh(q) = (ra + rb)/2;
    ce(:, :, q) = [effc(tha, forms(q), g.sm_vref), effc(thb, forms(q), g.sm_vref)];
    ncq = 2*(1 + (forms(q) == 'M'));
    be(:, :, q) = [tha(ncq + (1:2)), thb(ncq + (1:2))];
    if ~isfinite(ra_fit) || ~isfinite(rb_fit)
        rh(q) = Inf;
    end
end
[~, qb] = min(rh);
if ~isfinite(rh(qb))
    return;
end
form = forms(qb);
th = fitsm(U, PSI, A, blk, K, form, sw, true(1, n), g, w0, sa);
nc = 2*(1 + (form == 'M'));
cal.prof = [];
if ~isempty(o.prof)
    % stage CF: profile of the cost over a common drag scale about the fit (wind and offset free at each scale)
    fr = [false(nc, 1); true(numel(th) - nc, 1)];
    J = NaN(size(o.prof));
    tq = cell(size(o.prof));
    for i = 1:numel(o.prof)
        t0 = th;
        t0(1:nc) = th(1:nc) + log(o.prof(i));
        tq{i} = lmfit(t0, U, PSI, A, blk, K, form, sw, true(1, n), g, sa, fr);
        rr = res(tq{i}, U, PSI, A, blk, K, form, sw, true(1, n), sa, g.sm_eps);
        J(i) = rr.'*rr;
    end
    cal.prof = [o.prof(:).'; J(:).'];
    r1 = res(th, U, PSI, A, blk, K, form, sw, true(1, n), sa, g.sm_eps);
    [jm, im] = min(J);
    if jm < r1.'*r1
        th = lmfit(tq{im}, U, PSI, A, blk, K, form, sw, true(1, n), g, sa);   % restart the free fit at the profile minimum
    end
end
c = reshape(exp(th(1:nc)), 2, []);
w = reshape(th(nc + 3:end), 2, K);
cal.ok = true;
cal.form = form;
cal.c = c;
cal.b = th(nc + (1:2));
cal.w = mean(w, 2);
c0 = effc(th, form, g.sm_vref);
cal.sig_rel = max(abs(ce(:, 1, qb) - ce(:, 2, qb))./(2*c0), g.sig_floor_rel);
cal.rmse_hold = rh;
[rf, Jf] = res(th, U, PSI, A, blk, K, form, sw, true(1, n), sa, g.sm_eps);
cal.cost = rf.'*rf;                 % the final fit's cost (logged; stage CF test: multi-start never raises it)
s2 = rf.'*rf/max(numel(rf) - numel(th), 1);   % residual variance factor of the final fit
Cth = s2*pinv(Jf.'*Jf);             % least-squares covariance of the final fit
% stage CF: the effective coefficient's least-squares (inverse Fisher information) relative standard error, per axis
% (d c_eff / d log c); always logged as cal.sig_ls; with g.sm_sig_ls it also floors sig_rel
cc = reshape(exp(th(1:nc)), 2, []);
for i = 1:2
    gv = zeros(numel(th), 1);
    switch form
        case 'L'
            gv(i) = cc(i, 1);
        case 'Q'
            gv(i) = cc(i, 1)*g.sm_vref;
        otherwise
            gv(i) = cc(i, 1);
            gv(2 + i) = cc(i, 2)*g.sm_vref;
    end
    cal.sig_ls(i) = sqrt(max(gv.'*Cth*gv, 0))/c0(i);
end
% stage CF: the lag-1 autocorrelation of the final fit's accelerometer residuals, per axis (always logged as cal.ac)
ea = reshape(rf(1:2*n), 2, n);
for i = 1:2
    e1 = ea(i, :) - mean(ea(i, :));
    cal.ac(i) = (e1(1:end - 1)*e1(2:end).')/max(e1*e1.', eps);
end
if o.sig_ac
    r1 = min(max(cal.ac, 0), o.ac_max);
    cal.sig_ls = cal.sig_ls.*sqrt((1 + r1)./(1 - r1));
end
if o.sig_ls
    cal.sig_rel = max(cal.sig_rel, cal.sig_ls);
end
if ~isempty(cal.prof)
    % stage CF: the profile interval of the common scale, as a relative standard deviation
    J = cal.prof(2, :) - min(cal.prof(2, :));
    ok = J <= o.prof_q*s2;
    sc = cal.prof(1, ok)/cal.prof(1, find(J == 0, 1));
    hw = (max(sc) - min(sc))/2;
    if ok(1) || ok(end)
        hw = Inf;                   % the interval reaches the grid's end: the scale is not pinned by the data
    end
    cal.sig_rel = max(cal.sig_rel, hw/o.prof_z*ones(2, 1));
end
seb = sqrt(max(diag(Cth(nc + (1:2), nc + (1:2))), 0));
cal.sig_b = max(abs(be(:, 1, qb) - be(:, 2, qb))/2, seb);   % stage BR: the two-half spread, floored at the fit's own
                                    % standard error (review: one split can give ~0) [m/s^2]
end

function c = effc(th, form, v)
% effective drag per unit mass and per m/s at airspeed v (for the uncertainty)
nc = 2*(1 + (form == 'M'));
cc = reshape(exp(th(1:nc)), 2, []);
switch form
    case 'L'
        c = cc(:, 1);
    case 'Q'
        c = cc(:, 1)*v;
    otherwise
        c = cc(:, 1) + cc(:, 2)*v;
end
end

function o = cfopts(g)
% stage CF options (defaults: the fit as before)
o = struct('starts', 1, 'sig_ls', false, 'prof', [], 'prof_q', NaN, 'prof_z', NaN, 'sig_ac', false, 'ac_max', NaN);
if isfield(g, 'sm_starts') && ~isempty(g.sm_starts)
    o.starts = g.sm_starts;
end
if isfield(g, 'sm_sig_ls') && ~isempty(g.sm_sig_ls)
    o.sig_ls = g.sm_sig_ls;
end
if isfield(g, 'sm_sig_ac') && ~isempty(g.sm_sig_ac) && g.sm_sig_ac
    o.sig_ac = true;
    o.ac_max = g.sm_ac_max;
end
if isfield(g, 'sm_prof') && ~isempty(g.sm_prof)
    o.prof = g.sm_prof;
    o.prof_q = g.sm_prof_q;
    o.prof_z = g.sm_prof_z;
end
end

function [th, s] = fitsm(U, PSI, A, blk, K, form, sw, use, g, w0, sa)
nc = 2*(1 + (form == 'M'));
switch form
    case 'L'
        c0 = g.sm_c0(:, 1);
    case 'Q'
        c0 = g.sm_c0(:, 2);
    otherwise
        c0 = g.sm_c0;
end
o = cfopts(g);
th = [];
fb = Inf;
for st = o.starts(:).'
    t0 = [log(c0(:)*st); 0; 0; repmat(w0(:), K, 1)];
    t1 = lmfit(t0, U, PSI, A, blk, K, form, sw, use, g, sa);
    r1 = res(t1, U, PSI, A, blk, K, form, sw, use, sa, g.sm_eps);
    if all(isfinite(t1)) && r1.'*r1 < fb
        fb = r1.'*r1;
        th = t1;
    end
end
if isempty(th)
    th = t1;                        % no finite start: as before (the caller marks it failed)
end
r = res(th, U, PSI, A, blk, K, form, sw, use, [1; 1], g.sm_eps);
e = r(1:2*numel(blk));
s = sqrt(sum(e.^2)/max(2*sum(use), 1));
if any(~isfinite(th))
    s = NaN;
end
end

function r = rmsout(th, U, PSI, A, blk, K, form, sel, ep)
e = res(th, U, PSI, A, blk, K, form, 1, sel, [1; 1], ep);
n = numel(blk);
e = reshape(e(1:2*n), 2, n);
r = sqrt(mean(mean(e(:, sel).^2)));
end

function [r, J] = res(th, U, PSI, A, blk, K, form, sw, use, sa, ep)
% residuals (accelerometer, unscaled; wind changes scaled by sw) and, if asked, the analytic Jacobian
n = numel(blk);
nc = 2*(1 + (form == 'M'));
cc = reshape(exp(th(1:nc)), 2, []);
b = th(nc + (1:2));
w = reshape(th(nc + 3:end), 2, K);
u = U - w(:, blk);
cp = cos(PSI);
sp = sin(PSI);
v = [cp.*u(1, :) + sp.*u(2, :); -sp.*u(1, :) + cp.*u(2, :)];
s = sqrt(sum(v.^2, 1)) + ep;      % ep: speed floor against 0/0 (g.sm_eps)
switch form
    case 'L'
        pr = -cc(:, 1).*v;
    case 'Q'
        pr = -cc(:, 1).*(s.*v);
    otherwise
        pr = -(cc(:, 1).*v + cc(:, 2).*(s.*v));
end
sa = sa(:).*ones(2, 1);
e = (A - pr - b)./sa;
e(:, ~use) = 0;
dw = diff(w, 1, 2)/sw;
r = [e(:); dw(:)];
if nargout < 2
    return;
end
np = numel(th);
J = zeros(numel(r), np);
for j = 1:n
    if ~use(j)
        continue;
    end
    rows = 2*j - 1:2*j;
    vj = v(:, j);
    sj = s(j);
    % d pred / d v (2 x 2), per axis i: pred_i = -(c1 v_i + c2 s v_i)
    for i = 1:2
        switch form
            case 'L'
                dpdv = -cc(i, 1)*[i == 1, i == 2];
                J(rows(i), i) = cc(i, 1)*vj(i)/sa(i);   % d e / d log c = -d pred / d log c = c v_i
            case 'Q'
                dpdv = -cc(i, 1)*(sj*[i == 1, i == 2] + vj(i)*vj.'/sj);
                J(rows(i), i) = cc(i, 1)*sj*vj(i)/sa(i);
            otherwise
                dpdv = -cc(i, 1)*[i == 1, i == 2] - cc(i, 2)*(sj*[i == 1, i == 2] + vj(i)*vj.'/sj);
                J(rows(i), i) = cc(i, 1)*vj(i)/sa(i);
                J(rows(i), 2 + i) = cc(i, 2)*sj*vj(i)/sa(i);
        end
        J(rows(i), nc + i) = -1/sa(i);   % d e / d b_i
        Rt = [cp(j), sp(j); -sp(j), cp(j)];   % v = Rt (u - w)
        kw = nc + 2 + 2*blk(j) - 1;
        J(rows(i), kw:kw + 1) = dpdv*Rt/sa(i);   % d e / d w = -d pred/d v * d v/d w = -dpdv * (-Rt)
    end
end
m = numel(e);
for k = 1:K - 1
    rw = m + (2*k - 1:2*k);
    kw = nc + 2 + 2*k - 1;
    J(rw, kw:kw + 1) = -eye(2)/sw;
    J(rw, kw + 2:kw + 3) = eye(2)/sw;
end
end

function th = lmfit(th, U, PSI, A, blk, K, form, sw, use, g, sa, fr)
% fr (optional, stage CF): logical mask of the free parameters (the others held)
if nargin < 12
    fr = true(numel(th), 1);
end
lam = g.sm_lam0;
[r, J] = res(th, U, PSI, A, blk, K, form, sw, use, sa, g.sm_eps);
f0 = r.'*r;
for it = 1:g.sm_iter
    H = J.'*J;
    gr = J.'*r;
    ok = false;
    while lam < g.sm_lam_max
        dth = zeros(numel(th), 1);
        dth(fr) = -(H(fr, fr) + lam*diag(diag(H(fr, fr)) + g.sm_eps))\gr(fr);
        r2 = res(th + dth, U, PSI, A, blk, K, form, sw, use, sa, g.sm_eps);
        if r2.'*r2 < f0
            th = th + dth;
            lam = lam/g.sm_lam_down;
            ok = true;
            break;
        end
        lam = lam*g.sm_lam_up;
    end
    if ~ok
        return;
    end
    [r, J] = res(th, U, PSI, A, blk, K, form, sw, use, sa, g.sm_eps);
    f1 = r.'*r;
    if abs(f0 - f1) < g.sm_tol*f0
        return;
    end
    f0 = f1;
end
end
