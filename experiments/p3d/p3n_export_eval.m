function q = p3n_export_eval(e, j, te, Wv, dref, xp)
%P3N_EXPORT_EVAL The evaluation columns of one (segment, flyer) final pass (ticket T-L): AP_EXPORT's rules (its local
%   helpers lfin, stoprule, dentry copied) on an env log in the 2D layout, plus the 3D columns.
%   xp.corr true (stage SPEED, SPEED_criteria.md Section 4; absent otherwise): a flight whose TRUE position is more than W/2 from the mission's line counts as
%   lost from there on, like one whose estimate is wrong by more than W/2 (a drone pushed off its line has left the corridor even if it knows it).
%   q = P3N_EXPORT_EVAL(e, j, te, Wv, dref, xp): e the env log, j the flyer's bank index (1), te the final entry [s after
%   the first loss], Wv corridor widths [m], dref 'p0' | 'entry', xp = P3N_EXPORT_PARAMS. Samples are those with t > te.
%   q.r95 (own 95 % position bound at the first sample), q.kd (1 x 2), q.L, q.cen (1 x |Wv|), q.st (1 x 2 |Wv| |CF|,
%   [ds, dg] per W and scale), q.nees60 (OC_NEES), and 3D: q.alt_err (median |D error|), q.nees3_60 (3-DoF NEES at the
%   same sample as nees60). Empty q.r95 = NaN when there is no sample after te.
k = find(e.t > te);
q = struct('r95', NaN, 'kd', [NaN NaN], 'L', NaN(1, numel(Wv)), 'cen', NaN(1, numel(Wv)), ...
    'st', NaN(1, 2*numel(Wv)*numel(xp.CF)), 'nees60', NaN, 'alt_err', NaN, 'nees3_60', NaN, 'wh', [NaN NaN]);
if isempty(k)
    return;
end
xt = zeros(1, numel(e.t));
if isfield(xp, 'corr') && xp.corr
    xt = abs(e.pt(2, :));                   % stage SPEED: the true distance from the mission's line (North through the origin, E = 0)
end
k0 = k(1);
q.wh = wind_pre(e, te, xp);
pl = e.Pp(3*j + (1:3), k0);
q.r95 = sqrt(xp.chi2_95*max(eig([pl(1) pl(2); pl(2) pl(3)])));
q.kd = e.kd(2*j + (1:2), k0).';
dk = dentry(e, k, te, dref);
[q.L, q.cen] = lfin(e, k, j, Wv, dk, xt);
i2 = 0;
for iw = 1:numel(Wv)
    for ic = 1:numel(xp.CF)
        [ds, dg] = stoprule(e, j, k, Wv(iw), xp.chi2_95*xp.CF(ic)^2, dk, xt);
        q.st(i2 + (1:2)) = [ds, dg];
        i2 = i2 + 2;
    end
end
qn = oc_nees(e, j, te, xp.tau_nees);
q.nees60 = qn.nees;
if isfield(e, 'ez') && ~isempty(e.ez)
    q.alt_err = median(abs(e.ez(k)));
    [dmin, kn] = min(abs(e.t - (te + xp.tau_nees)));
    if dmin <= 0.5
        e3 = [e.ev(2*j + (1:2), kn); e.ez(kn)];
        pp = e.Pp(3*j + (1:3), kn);
        pz = e.Pz(:, kn);
        P3 = [pp(1) pp(2) pz(2); pp(2) pp(3) pz(3); pz(2) pz(3) pz(1)];
        if ~any(isnan(e3)) && ~any(isnan(P3(:)))
            q.nees3_60 = e3.'*(P3\e3);
        end
    end
end
end

function dk = dentry(e, k, te, dref)
if strcmp(dref, 'entry')
    assert(isfield(e, 'pt') && size(e.pt, 2) == numel(e.t), 'p3n_export_eval:dref', 'dref ''entry'' needs env.pt in every log');
    k0 = find(e.t <= te, 1, 'last');
    if isempty(k0)
        k0 = k(1);
    end
    dk = sqrt(sum((e.pt(:, k) - e.pt(:, k0)).^2, 1));
else
    dk = e.d(k);
end
end

function [L, c] = lfin(e, k, j, Wv, dk, xt)
L = NaN(1, numel(Wv));
c = NaN(1, numel(Wv));
for q = 1:numel(Wv)
    kk = find(e.e(j + 1, k) > Wv(q)/2 | xt(k) > Wv(q)/2, 1);
    if isempty(kk)
        L(q) = dk(end);
        c(q) = 1;
    else
        L(q) = dk(kk);
        c(q) = 0;
    end
end
end

function [Ds, g] = stoprule(e2, j, k, W, c2, dk, xt)
% as SD_SUMMARY's STOPRULE without the timeout (copy of AP_EXPORT's): the first sample with sqrt(c2 lambda_max(P)) >= W/2;
% danger if the true error exceeded W/2 at or before it, or the log ended first
Ds = NaN;
g = NaN;
for i = 1:numel(k)
    kk = k(i);
    ev = e2.ev(2*j + (1:2), kk);
    pl = e2.Pp(3*j + (1:3), kk);
    if any(isnan(ev)) || any(isnan(pl))
        g = 1;
        Ds = dk(i);
        return;
    end
    out = norm(ev) > W/2 || xt(kk) > W/2;
    stop = sqrt(c2*max(eig([pl(1) pl(2); pl(2) pl(3)]))) >= W/2;
    if out
        g = 1;
        Ds = dk(i);
        if stop
            return;
        end
        for i2 = i + 1:numel(k)
            k2 = k(i2);
            pl = e2.Pp(3*j + (1:3), k2);
            if any(isnan(pl))
                break;
            end
            Ds = dk(i2);
            if sqrt(c2*max(eig([pl(1) pl(2); pl(2) pl(3)]))) >= W/2
                break;
            end
        end
        return;
    end
    if stop
        g = 0;
        Ds = dk(i);
        return;
    end
end
g = 0;
Ds = dk(end);
end

function w = wind_pre(e, te, xp)
% mean of the flyer's own horizontal wind estimate (N, E) over the samples in (te - xp.wh_win, te]; NaN when none (DG2 ticket, director 2026-12-14)
w = [NaN NaN];
if ~isfield(e, 'wind_hat') || size(e.wind_hat, 2) ~= numel(e.t)
    return;
end
kp = find(e.t > te - xp.wh_win & e.t <= te);
if ~isempty(kp)
    w = mean(e.wind_hat(1:2, kp), 2).';
end
end
