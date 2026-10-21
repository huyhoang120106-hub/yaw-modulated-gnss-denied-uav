function [R, txt] = wpt3_summary(t3, p1, est, dev, fresh, md_file)
%WPT3_SUMMARY WP-T3 results (analysis/decision_criterion_wpt3.md).
%   [R, txt] = WPT3_SUMMARY(t3, p1, est, dev, fresh, md_file), t3 = WPT3_PARAMS.
%     p1{l}: runs of level t3.p1_levels{l} at sigma_u 1.5 on t3.p1_seeds with est.E0,
%            est.A1, est.A1h (struct with field runs, sorted by seed)
%     est:   the Part 2 estimator ('A1h' or 'A1'); dev{i}, fresh{i}: runs of cell i
%            with est.(est) and est.E0 ([] for est = '' or cells not yet run)
%   R.p1(l): level, med (3 estimators x 2 tau), vs_e0 / vs_a1 (WPT3_PAIRED of A1h
%            against E0 / A1), holds (1 x 2: A1h >= best), better (1 x 2); R.wins
%   R.T(i):  Part 2 cells (WPC3_SUMMARY with rank t3.rank), as WPT2_SUMMARY
%   txt is the Markdown report, also written to md_file when given.
c3 = t3.t2.t.c3;
tau = c3.t_eval;
R.p1 = struct([]);
for l = 1:numel(p1)
    g.level = t3.p1_levels{l};
    nm = {'E0', 'A1', 'A1h'};
    e = zeros(numel(p1{l}.runs), numel(tau), 3);
    for k = 1:3
        e(:, :, k) = errors(p1{l}, nm{k}, tau);
    end
    g.names = nm;
    g.med = squeeze(median(e, 1)).';      % 3 x 2
    g.vs_e0 = wpt3_paired(e(:, :, 3), e(:, :, 1), c3);
    g.vs_a1 = wpt3_paired(e(:, :, 3), e(:, :, 2), c3);
    g.holds = g.vs_e0.red_ci(2, :) >= 0 & g.vs_a1.red_ci(2, :) >= 0;
    g.better = g.vs_e0.red_ci(1, :) > 0 & g.vs_a1.red_ci(1, :) > 0;
    if isempty(R.p1)
        R.p1 = g;
    else
        R.p1(l) = g;
    end
end
ran = ismember({R.p1.level}, t3.p1_run_levels);
R.wins = ~isempty(R.p1) && all(all(vertcat(R.p1(ran).holds)));
R.est = est;
c3.calib_rank = t3.rank;
c3.fresh_seeds = t3.fresh_seeds;
cells = t3.t2.t.cells;
R.T = struct([]);
for i = 1:numel(fresh)
    if isempty(fresh{i})
        continue;
    end
    S = wpc3_summary(rename(dev{i}, est), rename(fresh{i}, est), c3);
    r = struct('name', cells(i).name, 'level', cells(i).level, 'sigma', cells(i).sigma, 'S', S, 'recal', false);
    if isempty(R.T)
        R.T = r;
    else
        R.T(end + 1) = r;
    end
end
txt = report(R, t3, c3);
if nargin >= 6 && ~isempty(md_file)
    fid = fopen(md_file, 'w');
    fprintf(fid, '%s\n', txt);
    fclose(fid);
end
end

function res = rename(res, est)
% The summary of WPC3_SUMMARY reads est.A1: give it the Part 2 estimator.
for s = 1:numel(res.runs)
    e = res.runs(s).est;
    res.runs(s).est = struct('A1', e.(est), 'E0', e.E0);
end
end

function e = errors(res, name, tau)
R = res.runs;
e = zeros(numel(R), numel(tau));
for s = 1:numel(R)
    for k = 1:numel(tau)
        j = find(abs(R(s).t - R(s).t_loss - tau(k)) < 1e-9);
        e(s, k) = norm(R(s).est.(name).x_hat(1:2, j) - R(s).x_true(1:2, j));
    end
end
end

function txt = report(R, t3, c3)
yn = {'no', 'YES'};
L = {};
L{end+1} = sprintf('WP-T3. Criterion analysis/decision_criterion_wpt3.md.');
L{end+1} = '';
L{end+1} = sprintf('**Part 1: A1h against E0 and A1 (scenario H1, sigma_u = %.1f m/s, %d paired seeds).** Median error [m] at 60 / 120 s; 1 - med(A1h)/med(X) [95%% CI].', t3.p1_sigma, numel(t3.p1_seeds));
L{end+1} = '';
L{end+1} = '| level | E0 | A1 | A1h | A1h vs E0, 60 s | 120 s | A1h vs A1, 60 s | 120 s | A1h >= best 60 / 120 s |';
L{end+1} = '|---|---|---|---|---|---|---|---|---|';
for l = 1:numel(R.p1)
    g = R.p1(l);
    L{end+1} = sprintf('| %s | %.1f / %.1f | %.1f / %.1f | %.1f / %.1f | %+.0f%% [%+.0f, %+.0f] | %+.0f%% [%+.0f, %+.0f] | %+.0f%% [%+.0f, %+.0f] | %+.0f%% [%+.0f, %+.0f] | %s / %s |', ...
        g.level, g.med(1, :), g.med(2, :), g.med(3, :), 100*g.vs_e0.red(1), 100*g.vs_e0.red_ci(:, 1), 100*g.vs_e0.red(2), 100*g.vs_e0.red_ci(:, 2), ...
        100*g.vs_a1.red(1), 100*g.vs_a1.red_ci(:, 1), 100*g.vs_a1.red(2), 100*g.vs_a1.red_ci(:, 2), yn{1 + g.holds(1)}, yn{1 + g.holds(2)}); %#ok<AGROW>
end
L{end+1} = '';
L{end+1} = sprintf('A1h wins (criterion): %s. Part 2 estimator: %s.', yn{1 + R.wins}, R.est);
if isempty(R.T)
    txt = strjoin(L, sprintf('\n'));
    return;
end
T = R.T;
ok = arrayfun(@(r) r.S.success, T);
L{end+1} = '';
L{end+1} = sprintf('**Part 2: %d of %d cells pass** (rank %d of %d, one-sided %.0f%% bound of the %.1f%% quantile; %d fresh seeds %d-%d).', ...
    sum(ok), numel(T), t3.rank, numel(t3.dev_seeds), 100*t3.q_conf, 100*t3.q, numel(t3.fresh_seeds), min(t3.fresh_seeds), max(t3.fresh_seeds));
L{end+1} = '';
L{end+1} = '| cell | k(t) knots 0/30/60/90/120 s | dev cover 60 / 120 s | fresh 60 s [CP 95%] | fresh 120 s [CP 95%] | result |';
L{end+1} = '|---|---|---|---|---|---|';
for i = 1:numel(T)
    S = T(i).S;
    n = S.nf;
    L{end+1} = sprintf('| %s | %s | %.1f%% / %.1f%% | %d/%d [%.1f, %.1f] | %d/%d [%.1f, %.1f] | %s |', T(i).name, mat2str(S.k, 4), ...
        100*S.dev_cover, round(n*S.cover(1)), n, 100*S.cover_ci(:, 1), round(n*S.cover(2)), n, 100*S.cover_ci(:, 2), upper(yn{1 + S.success})); %#ok<AGROW>
end
hdr = '| cell |';
sep = '|---|';
for w = c3.widths
    hdr = sprintf('%s w = %g m |', hdr, w);
    sep = [sep '---|']; %#ok<AGROW>
end
L{end+1} = '';
L{end+1} = 'T_safe [s] on the fresh seeds, median [25th, 75th pct], censored share:';
L{end+1} = '';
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
L{end+1} = sprintf('%s against E0 on the fresh seeds (median error [m], 95%% CI; 1 - est/E0):', R.est);
L{end+1} = '';
L{end+1} = '| cell | est 60 s | E0 60 s | red. 60 s | est 120 s | E0 120 s | red. 120 s |';
L{end+1} = '|---|---|---|---|---|---|---|';
for i = 1:numel(T)
    S = T(i).S;
    L{end+1} = sprintf('| %s | %.1f [%.1f, %.1f] | %.1f [%.1f, %.1f] | %+.0f%% [%+.0f, %+.0f] | %.1f [%.1f, %.1f] | %.1f [%.1f, %.1f] | %+.0f%% [%+.0f, %+.0f] |', ...
        T(i).name, S.med_h1(1), S.med_h1_ci(:, 1), S.med_e0(1), S.med_e0_ci(:, 1), 100*S.red(1), 100*S.red_ci(:, 1), ...
        S.med_h1(2), S.med_h1_ci(:, 2), S.med_e0(2), S.med_e0_ci(:, 2), 100*S.red(2), 100*S.red_ci(:, 2)); %#ok<AGROW>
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
