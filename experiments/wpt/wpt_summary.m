function [T, txt] = wpt_summary(t, dev, fresh, md_file)
%WPT_SUMMARY WP-T per-cell calibration, validation and report (decision_criterion_wpt.md).
%   [T, txt] = WPT_SUMMARY(t, dev, fresh, md_file), t = WPT_PARAMS, dev{i} and
%   fresh{i} the WPC2_MONTE_CARLO results of cell t.cells(i). Per cell i:
%     T(i).name, level, sigma
%     T(i).S1 = WPC3_SUMMARY with the WP-C3 calibration (48 of 50 seeds)
%     T(i).S2 = the recalibration (rank t.recal_rank) when S1 fails, else []
%     T(i).S  = the final one (S2 if run, else S1); T(i).recal (logical)
%   txt is the Markdown report, also written to md_file when given.
nc = numel(t.cells);
T = struct([]);
for i = 1:nc
    c = t.cells(i);
    c3 = t.c3;
    c3.fresh_seeds = t.fresh_seeds;
    S1 = wpc3_summary(dev{i}, fresh{i}, c3);
    r = struct('name', c.name, 'level', c.level, 'sigma', c.sigma, 'S1', S1, 'S2', [], 'S', S1, 'recal', false);
    if ~S1.success
        c3.calib_rank = t.recal_rank;
        r.S2 = wpc3_summary(dev{i}, fresh{i}, c3);
        r.S = r.S2;
        r.recal = true;
    end
    if isempty(T)
        T = r;
    else
        T(i) = r;
    end
end
ok = all(arrayfun(@(r) r.S1.success, T));
yn = {'FAIL', 'PASS'};
L = {};
L{end+1} = sprintf('WP-T: T_safe regime map of H1 + k(t). %d cells, %d development seeds (k(t)) and %d fresh seeds (%d-%d) per cell. Criterion analysis/decision_criterion_wpt.md.', ...
    nc, numel(t.dev_seeds), numel(t.fresh_seeds), min(t.fresh_seeds), max(t.fresh_seeds));
L{end+1} = '';
L{end+1} = sprintf('**Criterion (all cells pass with the first calibration): %s** (%d of %d cells pass; %d recalibrated).', ...
    yn{1 + ok}, sum(arrayfun(@(r) r.S1.success, T)), nc, sum([T.recal]));
L{end+1} = '';
L{end+1} = '### Calibration and coverage (fresh seeds, at 60 / 120 s)';
L{end+1} = '';
L{end+1} = '| cell | IMU | sigma_u [m/s] | k(t) knots 0/30/60/90/120 s | dev cover 60 / 120 s | fresh coverage 60 s [CP 95%] | fresh coverage 120 s [CP 95%] | result |';
L{end+1} = '|---|---|---|---|---|---|---|---|';
for i = 1:nc
    L = cover_row(L, T(i), T(i).S1, '');
    if T(i).recal
        L = cover_row(L, T(i), T(i).S2, ' (recalibrated)');
    end
end
L{end+1} = '';
L{end+1} = '### T_safe [s] on the fresh seeds: median [25th, 75th pct], share censored at > 120 s';
L{end+1} = '';
hdr = '| cell | k(t) |';
sep = '|---|---|';
for w = t.c3.widths
    hdr = sprintf('%s w = %g m |', hdr, w);
    sep = [sep '---|']; %#ok<AGROW>
end
L{end+1} = hdr;
L{end+1} = sep;
for i = 1:nc
    L = tsafe_row(L, T(i), T(i).S1, 'first');
    if T(i).recal
        L = tsafe_row(L, T(i), T(i).S2, 'recalibrated');
    end
end
L{end+1} = '';
L{end+1} = '### False confidence: seeds whose true error leaves the corridor while the rule says continue [CP 95%]; share of continue points';
L{end+1} = '';
L{end+1} = hdr;
L{end+1} = sep;
for i = 1:nc
    L = fc_row(L, T(i), T(i).S1, 'first');
    if T(i).recal
        L = fc_row(L, T(i), T(i).S2, 'recalibrated');
    end
end
L{end+1} = '';
L{end+1} = '### H1 against E0 on the fresh seeds (median current horizontal error [m], 95% bootstrap CI; paired reduction 1 - H1/E0)';
L{end+1} = '';
L{end+1} = '| cell | H1 60 s | E0 60 s | reduction 60 s | H1 120 s | E0 120 s | reduction 120 s |';
L{end+1} = '|---|---|---|---|---|---|---|';
for i = 1:nc
    S = T(i).S1;
    L{end+1} = sprintf('| %s | %.1f [%.1f, %.1f] | %.1f [%.1f, %.1f] | %+.0f%% [%+.0f, %+.0f] | %.1f [%.1f, %.1f] | %.1f [%.1f, %.1f] | %+.0f%% [%+.0f, %+.0f] |', ...
        T(i).name, S.med_h1(1), S.med_h1_ci(:, 1), S.med_e0(1), S.med_e0_ci(:, 1), 100*S.red(1), 100*S.red_ci(:, 1), ...
        S.med_h1(2), S.med_h1_ci(:, 2), S.med_e0(2), S.med_e0_ci(:, 2), 100*S.red(2), 100*S.red_ci(:, 2)); %#ok<AGROW>
end
txt = strjoin(L, sprintf('\n'));
if nargin >= 4 && ~isempty(md_file)
    fid = fopen(md_file, 'w');
    fprintf(fid, '%s\n', txt);
    fclose(fid);
end
end

function L = cover_row(L, r, S, tag)
yn = {'FAIL', 'PASS'};
n = S.nf;
L{end+1} = sprintf('| %s%s | %s | %.1f | %s | %.0f%% / %.0f%% | %.0f%% (%d/%d) [%.1f, %.1f] | %.0f%% (%d/%d) [%.1f, %.1f] | %s |', ...
    r.name, tag, r.level, r.sigma, mat2str(S.k, 4), 100*S.dev_cover, 100*S.cover(1), round(n*S.cover(1)), n, 100*S.cover_ci(:, 1), ...
    100*S.cover(2), round(n*S.cover(2)), n, 100*S.cover_ci(:, 2), yn{1 + S.success});
end

function L = tsafe_row(L, r, S, tag)
s = sprintf('| %s | %s |', r.name, tag);
for i = 1:numel(S.tsafe)
    q = S.tsafe(i);
    s = sprintf('%s %s [%s, %s], %.0f%% |', s, fmt(q.med), fmt(q.p25), fmt(q.p75), 100*q.cens);
end
L{end+1} = s;
end

function L = fc_row(L, r, S, tag)
s = sprintf('| %s | %s |', r.name, tag);
for i = 1:numel(S.fc)
    f = S.fc(i);
    s = sprintf('%s %.0f%% [%.1f, %.1f]; %.2f%% |', s, 100*f.seeds, 100*f.ci, 100*f.points);
end
L{end+1} = s;
end

function s = fmt(x)
if isinf(x)
    s = '> 120';
else
    s = sprintf('%.0f', x);
end
end
