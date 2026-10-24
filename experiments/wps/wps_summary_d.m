function [D, txt] = wps_summary_d(s, RA)
%WPS_SUMMARY_D WP-S Part D: error at 120 s, E0-fixed-heading vs the chosen policy and H1.
%   [D, txt] = WPS_SUMMARY_D(s, RA), RA = WPS_SUMMARY_A. Per level (D.lv(l)), at
%   120 s: rows (name, estimator, policy, med, med_ci, red vs E0-P0 with CI) for
%   E0 under P0, A1 and E0 under RA.best, and A1 and E0 under H1 (random t_loss);
%   best = the estimator with the lower median under RA.best, sig = whether the
%   paired CI of 1 - A1/E0 excludes 0.
nt = numel(s.t_eval);
c3 = struct('boot_n', s.boot_n, 'boot_seed', s.boot_seed);
rows = {'E0-fixed-heading', 'E0', 'P0'; 'chosen, A1', 'A1', RA.best; 'chosen, E0', 'E0', RA.best; ...
    'H1 (known t_loss), A1', 'A1', 'H1'; 'H1 (known t_loss), E0', 'E0', 'H1'};
for l = 1:numel(RA.lv)
    g = RA.lv(l);
    d.level = g.level;
    for r = 1:size(rows, 1)
        j = find(strcmp(g.names, rows{r, 3}));
        o = g.vs_e0p0.(rows{r, 2})(j);
        d.rows(r) = struct('name', rows{r, 1}, 'est', rows{r, 2}, 'policy', rows{r, 3}, 'med', o.med_a(nt), ...
            'med_ci', o.med_a_ci(:, nt), 'red', o.red(nt), 'red_ci', o.red_ci(:, nt));
    end
    jb = find(strcmp(g.names, RA.best));
    pr = wpt3_paired(g.e.A1(:, jb, nt), g.e.E0(:, jb, nt), c3);
    if pr.med_a < pr.med_b
        d.best = 'A1';
    else
        d.best = 'E0';
    end
    d.sig = pr.red_ci(1) > 0 || pr.red_ci(2) < 0;
    d.a1_vs_e0 = pr;
    if l == 1
        D.lv = d;
    else
        D.lv(l) = d;
    end
    clear d;
end
D.best = RA.best;
L = {};
L{end+1} = sprintf('WP-S Part D: median error at 120 s after t_loss [m] (95%% CI) and 1 - X/(E0-fixed-heading) (paired 95%% CI); chosen policy %s.', RA.best);
L{end+1} = '';
L{end+1} = ['| row |' sprintf(' %s |', s.levels{:})];
L{end+1} = ['|---|' repmat('---|', 1, numel(s.levels))];
for r = 1:size(rows, 1)
    q = sprintf('| %s |', rows{r, 1});
    for l = 1:numel(D.lv)
        x = D.lv(l).rows(r);
        q = sprintf('%s %.1f [%.1f, %.1f], %+.0f%% [%+.0f, %+.0f] |', q, x.med, x.med_ci, 100*x.red, 100*x.red_ci);
    end
    L{end+1} = q; %#ok<AGROW>
end
q = '| best estimator for the chosen policy (1 - A1/E0) |';
for l = 1:numel(D.lv)
    x = D.lv(l);
    tag = '';
    if ~x.sig
        tag = ', not significant';
    end
    q = sprintf('%s %s (%+.0f%% [%+.0f, %+.0f]%s) |', q, x.best, 100*x.a1_vs_e0.red, 100*x.a1_vs_e0.red_ci, tag);
end
L{end+1} = q;
txt = strjoin(L, sprintf('\n'));
end
