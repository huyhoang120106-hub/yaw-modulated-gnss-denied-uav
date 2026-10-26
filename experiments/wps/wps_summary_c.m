function [R, txt] = wps_summary_c(s, dev, fresh, policy)
%WPS_SUMMARY_C WP-S Part C: the WP-T3 overbound with the chosen policy.
%   [R, txt] = WPS_SUMMARY_C(s, dev, fresh, policy): dev{i}, fresh{i} the WPS_SIMULATE
%   outputs of cell s.t.cells(i) on the development / fresh seeds ([] = not run).
%   Each run is read on its own time axis from t_loss (the log starts at t_loss) by
%   WPC3_SUMMARY with the rank s.rank (WPT2_RANK(300, 0.975, 0.95)) and the fresh
%   seeds s.fresh_seeds. R.T(i): name, level, sigma, S (WPC3_SUMMARY), recal = false.
c3 = s.t.c3;
c3.calib_rank = s.rank;
c3.fresh_seeds = s.fresh_seeds;
cells = s.t.cells;
R.policy = policy;
R.T = struct([]);
for i = 1:numel(cells)
    if isempty(fresh{i})
        continue;
    end
    S = wpc3_summary(as_res(dev{i}), as_res(fresh{i}), c3);
    r = struct('name', cells(i).name, 'level', cells(i).level, 'sigma', cells(i).sigma, 'S', S, 'recal', false);
    if isempty(R.T)
        R.T = r;
    else
        R.T(end + 1) = r;
    end
end
txt = report(R, s, c3);
end

function res = as_res(rr)
% WPS_SIMULATE outputs (one policy) as the runs WPC3_SUMMARY reads.
runs = struct('seed', {}, 't', {}, 't_loss', {}, 'x_true', {}, 'est', {});
for n = 1:numel(rr)
    o = rr(n).pol(1);
    runs(n) = struct('seed', rr(n).seed, 't', o.t, 't_loss', rr(n).t_loss, 'x_true', o.x_true, ...
        'est', struct('A1', o.est.A1, 'E0', o.est.E0));
end
res.runs = runs;
end

function txt = report(R, s, c3)
yn = {'no', 'YES'};
T = R.T;
ok = arrayfun(@(r) r.S.success, T);
L = {};
L{end+1} = sprintf('WP-S Part C: the WP-T3 overbound with policy %s, random t_loss in [%g, %g] s. Criterion analysis/decision_criterion_wps.md.', ...
    R.policy, s.t_loss_range);
L{end+1} = '';
L{end+1} = sprintf('**%d of %d cells pass** (rank %d of %d, one-sided %.0f%% bound of the %.1f%% quantile; %d fresh seeds %d-%d).', ...
    sum(ok), numel(T), s.rank, numel(s.dev_seeds), 100*s.q_conf, 100*s.q, numel(s.fresh_seeds), min(s.fresh_seeds), max(s.fresh_seeds));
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
    q = sprintf('| %s |', T(i).name);
    for j = 1:numel(T(i).S.tsafe)
        t = T(i).S.tsafe(j);
        q = sprintf('%s %s [%s, %s], %.0f%% |', q, fmt(t.med), fmt(t.p25), fmt(t.p75), 100*t.cens);
    end
    L{end+1} = q; %#ok<AGROW>
end
L{end+1} = '';
L{end+1} = 'False confidence: seeds [CP 95%]; share of continue points:';
L{end+1} = '';
L{end+1} = hdr;
L{end+1} = sep;
for i = 1:numel(T)
    q = sprintf('| %s |', T(i).name);
    for j = 1:numel(T(i).S.fc)
        f = T(i).S.fc(j);
        q = sprintf('%s %.1f%% [%.1f, %.1f]; %.2f%% |', q, 100*f.seeds, 100*f.ci, 100*f.points);
    end
    L{end+1} = q; %#ok<AGROW>
end
L{end+1} = '';
L{end+1} = 'A1 against E0 on the fresh seeds (median error [m], 95% CI; 1 - A1/E0):';
L{end+1} = '';
L{end+1} = '| cell | A1 60 s | E0 60 s | red. 60 s | A1 120 s | E0 120 s | red. 120 s |';
L{end+1} = '|---|---|---|---|---|---|---|';
for i = 1:numel(T)
    S = T(i).S;
    L{end+1} = sprintf('| %s | %.1f [%.1f, %.1f] | %.1f [%.1f, %.1f] | %+.0f%% [%+.0f, %+.0f] | %.1f [%.1f, %.1f] | %.1f [%.1f, %.1f] | %+.0f%% [%+.0f, %+.0f] |', ...
        T(i).name, S.med_h1(1), S.med_h1_ci(:, 1), S.med_e0(1), S.med_e0_ci(:, 1), 100*S.red(1), 100*S.red_ci(:, 1), ...
        S.med_h1(2), S.med_h1_ci(:, 2), S.med_e0(2), S.med_e0_ci(:, 2), 100*S.red(2), 100*S.red_ci(:, 2)); %#ok<AGROW>
end
txt = strjoin(L, sprintf('\n'));
end

function q = fmt(x)
if isinf(x)
    q = '> 120';
else
    q = sprintf('%.0f', x);
end
end
