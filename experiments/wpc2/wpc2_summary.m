function [S, txt] = wpc2_summary(F, c2, md_file)
%WPC2_SUMMARY WP-C2 tables (criterion: analysis/decision_criterion_wpc2.md).
%   [S, txt] = WPC2_SUMMARY(F, c2, md_file). F.base, F.H1, F.H3: results of
%   WPC2_MONTE_CARLO for the base scenario (A1, H2, H4a, H4b, H5) and the H1, H3
%   scenarios (A1); optional F.HC (the combination run, F.HC.est = its estimator
%   field) and F.fresh (the best configuration on the fresh seeds, with
%   F.fresh.est). Returns per case the WPC2_METRICS fields, the helpful flags,
%   S.hc (the combination: scenario and estimator), S.best, S.k_raw, S.k and,
%   with F.fresh, S.cover (coverage at t_eval) and S.cover_ci.
c = c2.c;
cases = {'A1', 'H1', 'H2', 'H3', 'H4a', 'H4b', 'H5'};
src = struct('A1', {{'base', 'A1'}}, 'H1', {{'H1', 'A1'}}, 'H2', {{'base', 'H2'}}, ...
    'H3', {{'H3', 'A1'}}, 'H4a', {{'base', 'H4a'}}, 'H4b', {{'base', 'H4b'}}, 'H5', {{'base', 'H5'}});
for i = 1:numel(cases)
    sc = src.(cases{i});
    S.(cases{i}) = wpc2_metrics(F.(sc{1}), sc{2}, c);
    S.(cases{i}).scenario = sc{1};
    S.(cases{i}).est = sc{2};
end
a = S.A1;
helpful = {};
for i = 2:numel(cases)
    r = S.(cases{i});
    better = r.ba_abs <= (1 - c2.help_ba)*a.ba_abs || r.nees_frac >= a.nees_frac + c2.help_nees;
    ok = all(r.med <= (1 + c2.help_err)*a.med);
    S.(cases{i}).helpful = better && ok;
    if S.(cases{i}).helpful
        helpful{end + 1} = cases{i}; %#ok<AGROW>
    end
end
S.A1.helpful = false;
if all(ismember({'H4a', 'H4b'}, helpful))
    if S.H4a.nees_frac >= S.H4b.nees_frac
        helpful(strcmp(helpful, 'H4b')) = [];
    else
        helpful(strcmp(helpful, 'H4a')) = [];
    end
end
S.helpful = helpful;
scen = intersect({'H1', 'H3'}, helpful);
estp = setdiff(helpful, {'H1', 'H3'});
if isempty(scen)
    S.hc.scenario = 'base';
else
    S.hc.scenario = strjoin(scen, '+');
end
if isempty(estp)
    S.hc.est = 'A1';
else
    S.hc.est = strjoin(estp, '+');
end
S.hc.run = numel(helpful) >= 2;
all_cases = cases;
if isfield(F, 'HC')
    S.HC = wpc2_metrics(F.HC, F.HC.est, c);
    S.HC.scenario = S.hc.scenario;
    S.HC.est = S.hc.est;
    S.HC.helpful = NaN;
    all_cases{end + 1} = 'HC';
end
% Part 2: best configuration, inflation factor
fr = cellfun(@(nm) S.(nm).nees_frac, all_cases);
md = cellfun(@(nm) S.(nm).med(1), all_cases);
cand = find(fr == max(fr));
[~, b] = min(md(cand));
S.best = all_cases{cand(b)};
nb = S.(S.best).nees_eval;
m = ceil(c2.cover*size(nb, 1));
q = sort(nb, 1);
S.k_raw = sqrt(max(q(m, :))/c2.chi2_2_95);
S.k = max(c2.k_min, S.k_raw);
S.dev_cover = mean(nb/S.k^2 <= c2.chi2_2_95, 1);
if isfield(F, 'fresh')
    fm = wpc2_metrics(F.fresh, F.fresh.est, c);
    S.fresh = fm;
    hit = fm.nees_eval/S.k^2 <= c2.chi2_2_95;
    S.cover = mean(hit, 1);
    S.cover_ci = zeros(2, size(hit, 2));
    for i = 1:size(hit, 2)
        S.cover_ci(:, i) = wpc2_cp(sum(hit(:, i)), size(hit, 1)).';
    end
    S.validated = all(S.cover >= c2.cover);
end

yn = {'no', 'YES'};
L = {};
L{end+1} = sprintf('WP-C2, N = %d development seeds; times after t_loss; criterion analysis/decision_criterion_wpc2.md.', S.A1.N);
L{end+1} = '';
L{end+1} = sprintf('| case | scenario | estimator | b_a at t_loss [m/s^2] | b_a [sigma] | NEES in band | NEES %d / %d s | error median [m] | vs own E0 | gap to truth-model PCRB | conditions NEES / gap / error | helpful vs A1 |', c.t_eval);
L{end+1} = '|---|---|---|---|---|---|---|---|---|---|---|---|';
for i = 1:numel(all_cases)
    nm = all_cases{i};
    r = S.(nm);
    if isnan(r.helpful)
        hs = '-';
    else
        hs = yn{1 + r.helpful};
    end
    L{end+1} = sprintf('| %s | %s | %s | %.3f | %.1f | %.0f%% | %.2f / %.2f | %.1f / %.1f | %+.0f%% / %+.0f%% | %+.0f%% / %+.0f%% | %s / %s / %s | %s |', ...
        nm, r.scenario, r.est, r.ba_abs, r.ba_sig, 100*r.nees_frac, r.nees, r.med, 100*r.red, 100*r.gap, ...
        yn{1 + r.c_nees}, yn{1 + r.c_gap}, yn{1 + r.c_err}, hs); %#ok<AGROW>
end
L{end+1} = '';
hl = helpful;
if isempty(hl)
    hl = {'(none)'};
end
L{end+1} = sprintf('Helpful changes: %s. Combination HC: scenario %s, estimator %s (run: %s).', ...
    strjoin(hl, ', '), S.hc.scenario, S.hc.est, yn{1 + S.hc.run});
L{end+1} = sprintf('Part 2: best configuration %s; k_raw = %.3f, k = %.3f; development coverage at %d / %d s: %.0f%% / %.0f%%.', ...
    S.best, S.k_raw, S.k, c.t_eval, 100*S.dev_cover);
if isfield(S, 'cover')
    L{end+1} = sprintf('Validation on fresh seeds %d-%d (N = %d), k fixed: coverage %.0f%% [%.0f, %.0f] at %d s, %.0f%% [%.0f, %.0f] at %d s (Clopper-Pearson 95%%); validated: %s.', ...
        min(c2.fresh_seeds), max(c2.fresh_seeds), S.fresh.N, 100*S.cover(1), 100*S.cover_ci(:, 1), c.t_eval(1), ...
        100*S.cover(2), 100*S.cover_ci(:, 2), c.t_eval(2), yn{1 + S.validated});
end
txt = strjoin(L, sprintf('\n'));
if nargin >= 3 && ~isempty(md_file)
    fid = fopen(md_file, 'w');
    fprintf(fid, '%s\n', txt);
    fclose(fid);
end
end
