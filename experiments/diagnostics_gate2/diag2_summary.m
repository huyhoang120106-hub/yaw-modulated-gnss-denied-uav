function s = diag2_summary(res, out_md)
%DIAG2_SUMMARY Metrics of the Gate 2 diagnostics (DIAG2_MONTE_CARLO result).
%   s = DIAG2_SUMMARY(res, out_md) prints one table (cases x metrics) and, if
%   out_md is given, writes it as Markdown. RMS and medians are over the runs;
%   times are after t_loss. Per case:
%     tse_fix, tse_alt   RMS TSE at d.t_report [m]
%     ratio              tse_fix./tse_alt (Gate 2 definition, here per case)
%     ratio_d0           D0 fixed / this case alternating
%     ratio_ci           95% interval of ratio at the gate time (p.proto2d.t_gate),
%                        paired bootstrap over the seeds (d.boot_n, d.boot_seed)
%     nees_before, nees_after   fraction of log samples with the mean NEES of
%                        p, v inside the two-sided chi^2 95% band, in
%                        d.nees_window_before / d.nees_window_after, [fixed, alt]
%     tilt_rms, tilt_peak  tilt error after t_loss: RMS over runs of the
%                        per-run time RMS; median of the per-run peak [rad], [fixed, alt]
%     leak               alternating minus fixed tilt peak (same seed), median
%                        [rad], and its median ratio to the predictions
%                        |c| Psi (linear) and 2 |c| sin(Psi/2) (chord), with
%                        |c| = |[S_xz, S_yz]| of the run
%     ba_tloss, tilt_tloss  RMS residual accelerometer bias [m/s^2] and tilt
%                        error [rad] at t_loss
%     dfte_after         RMS over runs of the per-run RMS FTE in d.fte_window_after,
%                        alternating minus fixed [m]
%     dfte_before        RMS FTE over the pre-loss sweep, this case minus D0 [m]
%     aug                D3: RMS true value, RMS error and RMS filter std of
%                        [S_zz; S_xz; S_yz] at t_loss and at the end
%   s.leak_fit: least-squares slope through zero and R^2 of the per-run leak
%   (alternating minus fixed tilt peak) against |c| Psi and 2 |c| sin(Psi/2),
%   pooled over the cases without GNSS-phase sweep or extra states that
%   share D0's setup otherwise (D0, D4a, D4b).
if nargin < 2
    out_md = '';
end
p = res.params;
d = res.diag;
% Summary-only settings added after a results file was written come from DIAG2_PARAMS.
dd = diag2_params(p);
f = fieldnames(dd);
for i = 1:numel(f)
    if ~isfield(d, f{i})
        d.(f{i}) = dd.(f{i});
    end
end
t_loss = p.outage.t_loss;
s.t_gate = p.proto2d.t_gate;
N = numel(res.seeds);
s.N = N;
s.band = 2*[gammaincinv(0.025, 4*N/2), gammaincinv(0.975, 4*N/2)]/N;
names = {res.config.name};
R0 = runs_of(res, 'D0');
for c = 1:numel(res.config)
    cs = d.cases(c);
    [Rf, Ra] = runs_of(res, cs.name);
    t = Ra(1).t - t_loss;
    k = arrayfun(@(tt) find(t >= tt - 1e-9, 1, 'first'), d.t_report);
    v.name = cs.name;
    v.desc = cs.desc;
    v.tse_fix = rms_runs(cat(1, Rf.tse), k);
    v.tse_alt = rms_runs(cat(1, Ra.tse), k);
    v.ratio = v.tse_fix./v.tse_alt;
    v.ratio_d0 = rms_runs(cat(1, R0.tse), k)./v.tse_alt;
    kg = find(t >= p.proto2d.t_gate - 1e-9, 1, 'first');
    v.ratio_ci = boot_ratio(cat(1, Rf.tse), cat(1, Ra.tse), kg, d);
    wb = window(t, d.nees_window_before);
    wa = window(t, d.nees_window_after);
    v.nees_before = [in_band(Rf, wb, s.band), in_band(Ra, wb, s.band)];
    v.nees_after = [in_band(Rf, wa, s.band), in_band(Ra, wa, s.band)];
    after = t > 1e-9;
    Tf = cat(1, Rf.tilt_err);
    Ta = cat(1, Ra.tilt_err);
    v.tilt_rms = [sqrt(mean(mean(Tf(:, after).^2, 2))), sqrt(mean(mean(Ta(:, after).^2, 2)))];
    pf = max(Tf(:, after), [], 2);
    pa = max(Ta(:, after), [], 2);
    v.tilt_peak = [median(pf), median(pa)];
    A = cat(2, Ra.aug_true);
    cmag = sqrt(sum(A(2:3, :).^2, 1)).';
    excess = pa - pf;
    has_c = cmag > 0;
    v.leak = [median(excess), NaN, NaN];
    if any(has_c)
        v.leak(2:3) = [median(excess(has_c)./(cmag(has_c)*cs.amp)), ...
            median(excess(has_c)./(2*cmag(has_c)*sin(cs.amp/2)))];
    end
    v.leak_pred = [median(cmag*cs.amp), median(2*cmag*sin(cs.amp/2))];
    v.leak_runs = [excess, cmag*cs.amp, 2*cmag*sin(cs.amp/2)];
    j0 = find(t >= -1e-9, 1, 'first');
    B = cat(2, Ra.ba_resid_tloss);
    v.ba_tloss = sqrt(mean(sum(B.^2, 1)));
    v.tilt_tloss = sqrt(mean(Ta(:, j0).^2));
    wf = window(t, d.fte_window_after);
    v.dfte_after = sqrt(mean(mean(cat(1, Ra.fte).^2 .* wf, 2)/mean(wf))) - ...
        sqrt(mean(mean(cat(1, Rf.fte).^2 .* wf, 2)/mean(wf)));
    v.dfte_before = NaN;
    if cs.pre_sweep
        wp = t >= Ra(1).t_sweep - t_loss - 1e-9 & t < -1e-9;
        v.dfte_before = sqrt(mean(mean(cat(1, Ra.fte).^2 .* wp, 2)/mean(wp))) - ...
            sqrt(mean(mean(cat(1, R0.fte).^2 .* wp, 2)/mean(wp)));
    end
    v.aug = [];
    if ~isempty(Ra(1).aug_hat)
        jl = numel(t);
        for jj = [j0, jl]
            H = cell2mat(arrayfun(@(r) r.aug_hat(:, jj), Ra, 'UniformOutput', false));
            S = cell2mat(arrayfun(@(r) r.aug_sd(:, jj), Ra, 'UniformOutput', false));
            v.aug = [v.aug, [sqrt(mean(A.^2, 2)), sqrt(mean((H - A).^2, 2)), sqrt(mean(S.^2, 2))]];
        end
    end
    s.case(c) = v;
end
s.t_report = d.t_report;
pool = [];
for c = 1:numel(d.cases)
    cs = d.cases(c);
    if ~cs.gyro_ideal && ~cs.pre_sweep && ~cs.aug
        pool = [pool; s.case(c).leak_runs]; %#ok<AGROW>
    end
end
s.leak_fit = zeros(2, 2);
for i = 1:2
    x = pool(:, 1 + i);
    y = pool(:, 1);
    kfit = (x.'*y)/(x.'*x);
    s.leak_fit(i, :) = [kfit, 1 - sum((y - kfit*x).^2)/sum((y - mean(y)).^2)];
end
s.leak_pool_n = size(pool, 1);
print_table(s, d, ~isempty(out_md), out_md);
end

function [Rf, Ra] = runs_of(res, name)
% Fixed-yaw and alternating runs of a case (fixed taken from cs.fixed_from if set).
c = find(strcmp({res.config.name}, name));
cs = res.diag.cases(c);
Ra = res.config(c).runs{strcmp(cs.policies, 'alternating')};
src = c;
if ~isempty(cs.fixed_from)
    src = find(strcmp({res.config.name}, cs.fixed_from));
end
pol = res.diag.cases(src).policies;
Rf = res.config(src).runs{strcmp(pol, 'fixed')};
end

function ci = boot_ratio(Tf, Ta, k, d)
% 95% percentile interval of RMS(Tf(:,k))/RMS(Ta(:,k)), seeds resampled in pairs.
rs = rand_stream(d.boot_seed);
n = size(Tf, 1);
idx = ceil(n*stream_rand(rs, n, d.boot_n));
Xf = reshape(Tf(idx(:), k), n, d.boot_n);
Xa = reshape(Ta(idx(:), k), n, d.boot_n);
r = sort(sqrt(mean(Xf.^2, 1)./mean(Xa.^2, 1)));
ci = r([ceil(0.025*d.boot_n), floor(0.975*d.boot_n)]);
end

function m = rms_runs(X, k)
m = sqrt(mean(X(:, k).^2, 1));
end

function w = window(t, lim)
w = t > lim(1) + 1e-9 & t <= lim(2) + 1e-9;
end

function f = in_band(R, w, band)
a = mean(cat(1, R.nees), 1);
f = mean(a(w) >= band(1) & a(w) <= band(2));
end

function print_table(s, d, to_file, out_md)
L = {};
tr = sprintf('%g/', d.t_report);
tr = tr(1:end-1);
L{end+1} = sprintf('Gate 2 diagnostics, N = %d development seeds; NEES band [%.2f, %.2f]; times after t_loss; [fixed, alternating] where two values.', ...
    s.N, s.band);
L{end+1} = '';
L{end+1} = sprintf('| case | setup | ratio fixed/alt at %s s | 95%% CI at %g s | D0 fixed / alt at %s s | RMS TSE alt at %s s [m] | NEES in band before t_loss | NEES in band after (0,%g] s | tilt err RMS after [mrad] | tilt peak median [mrad] | leak alt-fix [mrad] (obs/pred lin, chord) | b_a resid at t_loss [m/s^2] | tilt err at t_loss [mrad] | dFTE alt-fix (0,%g] s [m] | dFTE pre-loss sweep vs D0 [m] |', ...
    tr, s.t_gate, tr, tr, d.nees_window_after(2), d.fte_window_after(2));
L{end+1} = ['|', repmat('---|', 1, 15)];
for c = 1:numel(s.case)
    v = s.case(c);
    L{end+1} = sprintf('| %s | %s | %s | %.2f-%.2f | %s | %s | %.0f%%, %.0f%% | %.0f%%, %.0f%% | %.1f, %.1f | %.1f, %.1f | %.1f (%.2f, %.2f) | %.3f | %.2f | %.1f | %s |', ...
        v.name, v.desc, nums(v.ratio, '%.2f'), v.ratio_ci, nums(v.ratio_d0, '%.2f'), nums(v.tse_alt, '%.0f'), ...
        100*v.nees_before, 100*v.nees_after, 1e3*v.tilt_rms, 1e3*v.tilt_peak, ...
        1e3*v.leak(1), v.leak(2), v.leak(3), v.ba_tloss, 1e3*v.tilt_tloss, v.dfte_after, ...
        nanstr(v.dfte_before)); %#ok<AGROW>
end
for c = 1:numel(s.case)
    v = s.case(c);
    if ~isempty(v.aug)
        L{end+1} = ''; %#ok<AGROW>
        L{end+1} = sprintf('%s extra states [S_zz; S_xz; S_yz] (x 1e-3): RMS truth | RMS error at t_loss | RMS std at t_loss | RMS error at end | RMS std at end', v.name); %#ok<AGROW>
        names = {'S_zz', 'S_xz', 'S_yz'};
        for i = 1:3
            L{end+1} = sprintf('  %-5s %6.2f | %6.2f | %6.2f | %6.2f | %6.2f', names{i}, ...
                1e3*v.aug(i, 1), 1e3*v.aug(i, 2), 1e3*v.aug(i, 3), 1e3*v.aug(i, 5), 1e3*v.aug(i, 6)); %#ok<AGROW>
        end
    end
end
for c = 1:numel(s.case)
    v = s.case(c);
    L{end+1} = sprintf('%s predicted leak median: linear |c| Psi = %.1f mrad, chord 2|c| sin(Psi/2) = %.1f mrad', ...
        v.name, 1e3*v.leak_pred(1), 1e3*v.leak_pred(2)); %#ok<AGROW>
end
L{end+1} = sprintf('Leak fit over %d runs (D0, D4a, D4b): slope through zero %.2f (R^2 %.2f) against |c| Psi; %.2f (R^2 %.2f) against 2|c| sin(Psi/2)', ...
    s.leak_pool_n, s.leak_fit(1, :), s.leak_fit(2, :));
fprintf('%s\n', L{:});
if to_file
    fid = fopen(out_md, 'w');
    fprintf(fid, '%s\n', L{:});
    fclose(fid);
    fprintf('Wrote %s\n', out_md);
end
end

function str = nums(x, f)
str = strjoin(arrayfun(@(v) sprintf(f, v), x, 'UniformOutput', false), ' / ');
end

function str = nanstr(x)
if isnan(x)
    str = '-';
else
    str = sprintf('%.1f', x);
end
end
