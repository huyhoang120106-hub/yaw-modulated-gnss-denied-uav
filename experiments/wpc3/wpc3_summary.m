function [S, txt] = wpc3_summary(dev, fresh, c3, md_file)
%WPC3_SUMMARY WP-C3 calibration and validation (analysis/decision_criterion_wpc3.md).
%   [S, txt] = WPC3_SUMMARY(dev, fresh, c3, md_file): dev = the WP-C2 H1 runs on
%   the development seeds, fresh = WPC2_MONTE_CARLO('H1', {'A1'}) on the fresh
%   seeds (both with fields est.A1 and est.E0). Returns:
%     S.tau, S.kreq (dev), S.knots, S.k (knot values), S.dev_cover (at t_eval)
%     S.cover, S.cover_ci (fresh, at t_eval), S.success
%     S.tsafe(w): med, p10, p90, p25, p75, censored share, per-seed ts; S.fc(w): seeds with a false
%     continue (share, CP interval), share of continue points
%     S.med_h1, S.med_e0 (with bootstrap intervals), S.red (paired, interval)
%   c3.calib_rank, when present, replaces the order statistic ceil(cover x n) of
%   the calibration (WP-T recalibration: rank n covers every development seed).
cg = c3.c2.chi2_2_95;
[d2, ~, tau] = stats(dev, c3);
n = size(d2, 1);
m = ceil(c3.cover*n);
if isfield(c3, 'calib_rank')
    m = c3.calib_rank;
end
S.calib_rank = m;
q = sort(d2, 1);
S.tau = tau;
S.kreq = max(c3.k_min, sqrt(q(m, :)/cg));
[S.k, info] = wpc3_knots(tau, S.kreq, c3.knots, c3.k_step, c3.k_min);
S.knots = c3.knots;
S.kfun = info.kfun;
kt = info.kfun(tau);
je = arrayfun(@(t) find(abs(tau - t) < 1e-9), c3.t_eval);
S.dev_cover = mean(d2(:, je)./kt(je).^2 <= cg, 1);
S.dev_cover_all = min(mean(d2./kt.^2 <= cg, 1));
% fresh seeds
[d2f, Rf, ~, ef, e0f, lmax] = stats(fresh, c3);
nf = size(d2f, 1);
hit = d2f./kt.^2 <= cg;
S.cover = mean(hit(:, je), 1);
S.cover_ci = zeros(2, numel(je));
for i = 1:numel(je)
    S.cover_ci(:, i) = wpc2_cp(sum(hit(:, je(i))), nf, c3.cp_alpha).';
end
S.success = all(S.cover >= c3.cover) && all(S.cover_ci(1, :) >= c3.cp_lower_min);
S.nf = nf;
% T_safe and the continue/return rule
r95 = kt.*sqrt(cg*lmax);              % nf x ntau, onboard 95% radius
for i = 1:numel(c3.widths)
    wdt = c3.widths(i);
    ts = inf(nf, 1);
    fc = false(nf, 1);
    ncont = 0;
    nbad = 0;
    for s = 1:nf
        j = find(r95(s, :) >= wdt, 1, 'first');
        if ~isempty(j)
            ts(s) = tau(j);
            cont = 1:j - 1;
        else
            cont = 1:numel(tau);
        end
        bad = ef(s, cont) > wdt;
        fc(s) = any(bad);
        ncont = ncont + numel(cont);
        nbad = nbad + sum(bad);
    end
    tf = ts(isfinite(ts));
    S.tsafe(i).w = wdt;
    S.tsafe(i).cens = mean(~isfinite(ts));
    S.tsafe(i).ts = ts;
    if isempty(tf)
        S.tsafe(i).med = Inf;
        S.tsafe(i).p10 = Inf;
        S.tsafe(i).p90 = Inf;
        S.tsafe(i).p25 = Inf;
        S.tsafe(i).p75 = Inf;
    else
        tsc = ts;
        tsc(~isfinite(tsc)) = Inf;
        st = sort(tsc);
        S.tsafe(i).med = st(ceil(0.5*nf));
        S.tsafe(i).p10 = st(max(1, ceil(0.1*nf)));
        S.tsafe(i).p90 = st(ceil(0.9*nf));
        S.tsafe(i).p25 = st(max(1, ceil(0.25*nf)));
        S.tsafe(i).p75 = st(ceil(0.75*nf));
    end
    S.fc(i).w = wdt;
    S.fc(i).seeds = mean(fc);
    S.fc(i).ci = wpc2_cp(sum(fc), nf, c3.cp_alpha);
    S.fc(i).points = nbad/max(ncont, 1);
end
% H1 vs E0 at t_eval
rs = rand_stream(c3.boot_seed);
B = ceil(nf*stream_rand(rs, nf, c3.boot_n));
eh = ef(:, je);
e0 = e0f(:, je);
S.med_h1 = median(eh, 1);
S.med_e0 = median(e0, 1);
S.red = 1 - S.med_h1./S.med_e0;
S.med_h1_ci = zeros(2, numel(je));
S.med_e0_ci = zeros(2, numel(je));
S.red_ci = zeros(2, numel(je));
lo = max(1, round(0.025*c3.boot_n));
hi = round(0.975*c3.boot_n);
for i = 1:numel(je)
    a = eh(:, i);
    b = e0(:, i);
    mh = sort(median(a(B), 1));
    m0 = sort(median(b(B), 1));
    rr = sort(1 - median(a(B), 1)./median(b(B), 1));
    S.med_h1_ci(:, i) = [mh(lo); mh(hi)];
    S.med_e0_ci(:, i) = [m0(lo); m0(hi)];
    S.red_ci(:, i) = [rr(lo); rr(hi)];
end

yn = {'no', 'YES'};
L = {};
L{end+1} = sprintf('WP-C3: H1 (A1, sweeps also in the GNSS phase). Calibration on %d development seeds, validation on %d fresh seeds (%d-%d). Criterion analysis/decision_criterion_wpc3.md.', n, nf, min(c3.fresh_seeds), max(c3.fresh_seeds));
L{end+1} = '';
L{end+1} = sprintf('**Validation: %s.** Coverage of the inflated 95%% ellipse: %.1f%% [%.1f, %.1f] at %d s, %.1f%% [%.1f, %.1f] at %d s (Clopper-Pearson 95%%).', ...
    upper(yn{1 + S.success}), 100*S.cover(1), 100*S.cover_ci(:, 1), c3.t_eval(1), 100*S.cover(2), 100*S.cover_ci(:, 2), c3.t_eval(2));
L{end+1} = sprintf('k(t) knots at %s s after t_loss: %s. Development coverage %.0f%% / %.0f%% at %d / %d s (minimum over all 1 s points %.0f%%).', ...
    mat2str(c3.knots), mat2str(S.k, 4), 100*S.dev_cover, c3.t_eval, 100*S.dev_cover_all);
L{end+1} = '';
L{end+1} = '| half-width w [m] | T_safe median [s] | T_safe 10th / 90th pct [s] | censored (> 120 s) | false continue: seeds [CP 95%] | false continue: share of continue points |';
L{end+1} = '|---|---|---|---|---|---|';
for i = 1:numel(c3.widths)
    t = S.tsafe(i);
    f = S.fc(i);
    L{end+1} = sprintf('| %g | %s | %s / %s | %.0f%% | %.1f%% [%.1f, %.1f] | %.2f%% |', t.w, fmt(t.med), fmt(t.p10), fmt(t.p90), ...
        100*t.cens, 100*f.seeds, 100*f.ci, 100*f.points); %#ok<AGROW>
end
L{end+1} = '';
L{end+1} = '| time after t_loss | H1 median error [m] (95% CI) | E0 median error [m] (95% CI) | reduction 1 - H1/E0 (95% CI) |';
L{end+1} = '|---|---|---|---|';
for i = 1:numel(je)
    L{end+1} = sprintf('| %d s | %.1f [%.1f, %.1f] | %.1f [%.1f, %.1f] | %+.0f%% [%+.0f, %+.0f] |', c3.t_eval(i), S.med_h1(i), S.med_h1_ci(:, i), ...
        S.med_e0(i), S.med_e0_ci(:, i), 100*S.red(i), 100*S.red_ci(:, i)); %#ok<AGROW>
end
txt = strjoin(L, sprintf('\n'));
if nargin >= 4 && ~isempty(md_file)
    fid = fopen(md_file, 'w');
    fprintf(fid, '%s\n', txt);
    fclose(fid);
end
end

function [d2, R, tau, e, e0, lmax] = stats(res, c3)
% Per seed and 1 s point after t_loss: d2 = e' Ppp^-1 e of A1, its error, E0's
% error, and the largest eigenvalue of A1's Ppp.
R = res.runs;
N = numel(R);
t = R(1).t;
j0 = find(abs(t - R(1).t_loss) < 1e-9);
tau = t(j0:end) - R(1).t_loss;
tau = tau(tau <= c3.knots(end) + 1e-9);
jj = j0 - 1 + (1:numel(tau));
d2 = zeros(N, numel(tau));
e = zeros(N, numel(tau));
e0 = zeros(N, numel(tau));
lmax = zeros(N, numel(tau));
for s = 1:N
    o = R(s).est.A1;
    for k = 1:numel(jj)
        d = o.x_hat(1:2, jj(k)) - R(s).x_true(1:2, jj(k));
        P = o.Ppp(:, :, jj(k));
        d2(s, k) = d.'*(P\d);
        e(s, k) = norm(d);
        lmax(s, k) = max(eig((P + P.')/2));
        e0(s, k) = norm(R(s).est.E0.x_hat(1:2, jj(k)) - R(s).x_true(1:2, jj(k)));
    end
end
end

function s = fmt(x)
if isinf(x)
    s = '> 120';
else
    s = sprintf('%.0f', x);
end
end
