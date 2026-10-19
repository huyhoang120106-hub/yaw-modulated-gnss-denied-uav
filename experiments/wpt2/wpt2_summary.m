function [R, txt] = wpt2_summary(t2, dev, fresh, fixed, md_file)
%WPT2_SUMMARY WP-T2 results (analysis/decision_criterion_wpt2.md).
%   [R, txt] = WPT2_SUMMARY(t2, dev, fresh, fixed, md_file), t2 = WPT2_PARAMS;
%   dev{i}, fresh{i}: runs of cell t2.t.cells(i) on the 300 development and the 200
%   fresh seeds (scenario H1); fixed{i}: runs in scenario F on t2.yaw_seeds for the
%   sigma_u 1.5 cells of t2.yaw_levels ([] for the others). Each a struct with field
%   runs (seed, t, t_loss, x_true, est.<name>.x_hat / .Ppp), as WPC2_MONTE_CARLO.
%     R.T(i)    Part 1: name, level, sigma, S (WPC3_SUMMARY with rank t2.rank),
%               recal = false (for FIG_WPT_TSAFE)
%     R.yaw(l)  Part 2 per level: estimator A1 and E0, medians and paired differences
%     R.diag(l) Part 3 per level of t2.diag_levels: 8 medians, gap, residual gaps,
%               conclusion
%   Cells whose fresh{i} is empty are left out of Part 1 (partial summary).
%   txt is the Markdown report, also written to md_file when given.
c = t2.t.cells;
nc = numel(c);
c3 = t2.t.c3;
c3.calib_rank = t2.rank;
c3.fresh_seeds = t2.fresh_seeds;
R.T = struct([]);
for i = 1:nc
    if isempty(fresh{i})
        continue;
    end
    S = wpc3_summary(dev{i}, fresh{i}, c3);
    r = struct('name', c(i).name, 'level', c(i).level, 'sigma', c(i).sigma, 'S', S, 'recal', false);
    if isempty(R.T)
        R.T = r;
    else
        R.T(end + 1) = r;
    end
end
tau = c3.t_eval;
B = boot_index(numel(t2.yaw_seeds), c3);
% Part 2
for l = 1:numel(t2.yaw_levels)
    i = find(strcmp({c.level}, t2.yaw_levels{l}) & abs([c.sigma] - t2.yaw_sigma) < 1e-12);
    H = pick(dev{i}, t2.yaw_seeds);
    F = pick(fixed{i}, t2.yaw_seeds);
    y.level = t2.yaw_levels{l};
    for nm = {'A1', 'E0'}
        eh = errors(H, nm{1}, tau);
        ef = errors(F, nm{1}, tau);
        y.(nm{1}) = compare(eh, ef, B, c3);
    end
    if l == 1
        R.yaw = y;
    else
        R.yaw(l) = y;
    end
end
% Part 3
for l = 1:numel(t2.diag_levels)
    i = find(strcmp({c.level}, t2.diag_levels{l}) & abs([c.sigma] - t2.yaw_sigma) < 1e-12);
    H = pick(dev{i}, t2.yaw_seeds);
    F = pick(fixed{i}, t2.yaw_seeds);
    g.level = t2.diag_levels{l};
    g.names = {'E0', 'A1', 'H4a', 'Ct'};
    g.c_on = [true false false true];
    g.tilt_on = [false true false true];
    for k = 1:4
        g.eH(:, :, k) = errors(H, g.names{k}, tau);
        g.eF(:, :, k) = errors(F, g.names{k}, tau);
    end
    g.med = [median(g.eH, 1); median(g.eF, 1)];   % 2 (H1, F) x 2 (tau) x 4
    % gap and single switches: 1 - med(E0)/med(X), paired
    g.gap = compare(g.eH(:, :, 1), g.eH(:, :, 2), B, c3);        % A1 against E0, H1
    g.res_tilt = compare(g.eH(:, :, 1), g.eH(:, :, 3), B, c3);   % H4a against E0, H1
    g.res_c = compare(g.eH(:, :, 1), g.eH(:, :, 4), B, c3);      % Ct against E0, H1
    g.res_yaw = compare(g.eF(:, :, 1), g.eF(:, :, 2), B, c3);    % A1 against E0, F
    sig = g.gap.red_ci(1, :) > 0;
    rm = @(s) all(s.red_ci(1, sig) <= 0);
    g.gap_sig = sig;
    g.removes = [any(sig) && rm(g.res_tilt), any(sig) && rm(g.res_c), any(sig) && rm(g.res_yaw)];
    if ~any(sig)
        g.conclusion = 'the gap is not significant on these seeds: nothing to attribute';
    elseif any(g.removes)
        f = {'tilt noise', 'c states', 'yaw in the GNSS phase'};
        g.conclusion = ['removed by switching: ' strjoin(f(g.removes), ', ')];
    else
        g.conclusion = 'no single switch removes the gap: interaction (see the factorial)';
    end
    if l == 1
        R.diag = g;
    else
        R.diag(l) = g;
    end
end
txt = report(R, t2, c3);
if nargin >= 5 && ~isempty(md_file)
    fid = fopen(md_file, 'w');
    fprintf(fid, '%s\n', txt);
    fclose(fid);
end
end

function B = boot_index(n, c3)
rs = rand_stream(c3.boot_seed);
B = ceil(n*stream_rand(rs, n, c3.boot_n));
end

function res = pick(res, seeds)
% Runs of the given seeds, in that order.
s = [res.runs.seed];
[ok, j] = ismember(seeds, s);
if ~all(ok)
    error('wpt2_summary:seeds', 'Missing seeds, e.g. %d.', seeds(find(~ok, 1)));
end
res.runs = res.runs(j);
end

function e = errors(res, name, tau)
% Current horizontal error of estimator name at tau after t_loss: N x numel(tau).
R = res.runs;
e = zeros(numel(R), numel(tau));
for s = 1:numel(R)
    for k = 1:numel(tau)
        j = find(abs(R(s).t - R(s).t_loss - tau(k)) < 1e-9);
        e(s, k) = norm(R(s).est.(name).x_hat(1:2, j) - R(s).x_true(1:2, j));
    end
end
end

function o = compare(ea, eb, B, c3)
% Medians of a and b with bootstrap intervals; paired med(b) - med(a) and
% 1 - med(a)/med(b) with paired bootstrap intervals (columns: tau).
lo = max(1, round(0.025*c3.boot_n));
hi = round(0.975*c3.boot_n);
nt = size(ea, 2);
o.med_a = median(ea, 1);
o.med_b = median(eb, 1);
o.diff = o.med_b - o.med_a;
o.red = 1 - o.med_a./o.med_b;
[o.med_a_ci, o.med_b_ci, o.diff_ci, o.red_ci] = deal(zeros(2, nt));
for k = 1:nt
    a = ea(:, k);
    b = eb(:, k);
    ma = median(a(B), 1);
    mb = median(b(B), 1);
    v = sort(ma);
    o.med_a_ci(:, k) = [v(lo); v(hi)];
    v = sort(mb);
    o.med_b_ci(:, k) = [v(lo); v(hi)];
    v = sort(mb - ma);
    o.diff_ci(:, k) = [v(lo); v(hi)];
    v = sort(1 - ma./mb);
    o.red_ci(:, k) = [v(lo); v(hi)];
end
end

function txt = report(R, t2, c3)
yn = {'FAIL', 'PASS'};
T = R.T;
L = {};
L{end+1} = sprintf('WP-T2. Criterion analysis/decision_criterion_wpt2.md. Calibration rank %d of %d (one-sided %.0f%% upper bound of the %.0f%% quantile); %d fresh seeds %d-%d.', ...
    t2.rank, numel(t2.dev_seeds), 100*t2.q_conf, 100*t2.q, numel(t2.fresh_seeds), min(t2.fresh_seeds), max(t2.fresh_seeds));
L{end+1} = '';
ok = arrayfun(@(r) r.S.success, T);
L{end+1} = sprintf('**Part 1: %d of %d cells pass** (%d of %d cells summarized).', sum(ok), numel(T), numel(T), numel(t2.t.cells));
L{end+1} = '';
L{end+1} = '| cell | k(t) knots 0/30/60/90/120 s | dev cover 60 / 120 s | fresh 60 s [CP 95%] | fresh 120 s [CP 95%] | result |';
L{end+1} = '|---|---|---|---|---|---|';
for i = 1:numel(T)
    S = T(i).S;
    n = S.nf;
    L{end+1} = sprintf('| %s | %s | %.1f%% / %.1f%% | %d/%d [%.1f, %.1f] | %d/%d [%.1f, %.1f] | %s |', T(i).name, mat2str(S.k, 4), ...
        100*S.dev_cover, round(n*S.cover(1)), n, 100*S.cover_ci(:, 1), round(n*S.cover(2)), n, 100*S.cover_ci(:, 2), yn{1 + S.success}); %#ok<AGROW>
end
L{end+1} = '';
L{end+1} = 'T_safe [s] on the fresh seeds, median [25th, 75th pct], censored share:';
L{end+1} = '';
hdr = '| cell |';
sep = '|---|';
for w = c3.widths
    hdr = sprintf('%s w = %g m |', hdr, w);
    sep = [sep '---|']; %#ok<AGROW>
end
L{end+1} = hdr;
L{end+1} = sep;
for i = 1:numel(T)
    s = sprintf('| %s |', T(i).name);
    for j = 1:numel(T(i).S.tsafe)
        q = T(i).S.tsafe(j);
        s = sprintf('%s %s [%s, %s], %.0f%% |', s, fmt(q.med), fmt(q.p25), fmt(q.p75), 100*q.cens);
    end
    L{end+1} = s; %#ok<AGROW>
end
L{end+1} = '';
L{end+1} = 'False confidence: seeds [CP 95%]; share of continue points:';
L{end+1} = '';
L{end+1} = hdr;
L{end+1} = sep;
for i = 1:numel(T)
    s = sprintf('| %s |', T(i).name);
    for j = 1:numel(T(i).S.fc)
        f = T(i).S.fc(j);
        s = sprintf('%s %.1f%% [%.1f, %.1f]; %.2f%% |', s, 100*f.seeds, 100*f.ci, 100*f.points);
    end
    L{end+1} = s; %#ok<AGROW>
end
L{end+1} = '';
L{end+1} = 'H1 against E0 on the fresh seeds (median error [m], 95% CI; 1 - H1/E0):';
L{end+1} = '';
L{end+1} = '| cell | H1 60 s | E0 60 s | red. 60 s | H1 120 s | E0 120 s | red. 120 s |';
L{end+1} = '|---|---|---|---|---|---|---|';
for i = 1:numel(T)
    S = T(i).S;
    L{end+1} = sprintf('| %s | %.1f [%.1f, %.1f] | %.1f [%.1f, %.1f] | %+.0f%% [%+.0f, %+.0f] | %.1f [%.1f, %.1f] | %.1f [%.1f, %.1f] | %+.0f%% [%+.0f, %+.0f] |', ...
        T(i).name, S.med_h1(1), S.med_h1_ci(:, 1), S.med_e0(1), S.med_e0_ci(:, 1), 100*S.red(1), 100*S.red_ci(:, 1), ...
        S.med_h1(2), S.med_h1_ci(:, 2), S.med_e0(2), S.med_e0_ci(:, 2), 100*S.red(2), 100*S.red_ci(:, 2)); %#ok<AGROW>
end
L{end+1} = '';
L{end+1} = sprintf('**Part 2: yaw sweeps (H1) against fixed heading (F) in the GNSS phase, sigma_u = %.1f m/s, %d seeds.** Median error [m] [95%% CI]; med(F) - med(H1) [m]; 1 - med(H1)/med(F).', t2.yaw_sigma, numel(t2.yaw_seeds));
L{end+1} = '';
L{end+1} = '| level | estimator | tau | sweeps (H1) | fixed (F) | F - H1 [m] | 1 - H1/F |';
L{end+1} = '|---|---|---|---|---|---|---|';
for l = 1:numel(R.yaw)
    for nm = {'A1', 'E0'}
        o = R.yaw(l).(nm{1});
        for k = 1:numel(c3.t_eval)
            L{end+1} = sprintf('| %s | %s | %d s | %.1f [%.1f, %.1f] | %.1f [%.1f, %.1f] | %+.1f [%+.1f, %+.1f] | %+.0f%% [%+.0f, %+.0f] |', ...
                R.yaw(l).level, nm{1}, c3.t_eval(k), o.med_a(k), o.med_a_ci(:, k), o.med_b(k), o.med_b_ci(:, k), ...
                o.diff(k), o.diff_ci(:, k), 100*o.red(k), 100*o.red_ci(:, k)); %#ok<AGROW>
        end
    end
end
L{end+1} = '';
L{end+1} = sprintf('**Part 3: diagnosis at sigma_u = %.1f m/s, %d seeds.** Median error [m] at 60 / 120 s:', t2.yaw_sigma, numel(t2.yaw_seeds));
for l = 1:numel(R.diag)
    g = R.diag(l);
    L{end+1} = '';
    L{end+1} = sprintf('%s:', g.level);
    L{end+1} = '';
    L{end+1} = '| estimator | c states | tilt noise | yaw in GNSS phase (H1) | fixed heading (F) |';
    L{end+1} = '|---|---|---|---|---|';
    oo = {'off', 'on'};
    for k = 1:4
        L{end+1} = sprintf('| %s | %s | %s | %.1f / %.1f | %.1f / %.1f |', g.names{k}, oo{1 + g.c_on(k)}, oo{1 + g.tilt_on(k)}, ...
            g.med(1, :, k), g.med(2, :, k)); %#ok<AGROW>
    end
    L{end+1} = '';
    L{end+1} = '| comparison (against E0, same scenario) | 1 - med(E0)/med(X), 60 s | 120 s |';
    L{end+1} = '|---|---|---|';
    rows = {'gap: A1 (H1)', g.gap; 'tilt noise off: H4a (H1)', g.res_tilt; 'c states on: Ct (H1)', g.res_c; 'yaw in GNSS phase off: A1 (F)', g.res_yaw};
    for k = 1:size(rows, 1)
        o = rows{k, 2};
        L{end+1} = sprintf('| %s | %+.0f%% [%+.0f, %+.0f] | %+.0f%% [%+.0f, %+.0f] |', rows{k, 1}, 100*o.red(1), 100*o.red_ci(:, 1), 100*o.red(2), 100*o.red_ci(:, 2)); %#ok<AGROW>
    end
    L{end+1} = '';
    L{end+1} = sprintf('Conclusion (%s): %s.', g.level, g.conclusion);
end
txt = strjoin(L, sprintf('\n'));
end

function s = fmt(x)
if isinf(x)
    s = '> 120';
else
    s = sprintf('%.0f', x);
end
end
