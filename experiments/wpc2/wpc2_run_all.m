function [S, F] = wpc2_run_all(stage)
%WPC2_RUN_ALL WP-C2 end to end (criterion: analysis/decision_criterion_wpc2.md).
%   [S, F] = WPC2_RUN_ALL() runs, resuming from results/:
%     1. the base scenario (A1, H2, H4a, H4b, H5) and the H1, H3 scenarios (A1),
%        with the truth-model PCRB, on the development seeds;
%     2. the combination HC if at least two changes are helpful (WPC2_SUMMARY);
%     3. the best configuration on the fresh seeds (no PCRB), for the coverage;
%   and writes results/wpc2_summary.md. WPC2_RUN_ALL('summary') only summarizes
%   the existing files results/wpc2_{base,H1,H3,HC,fresh}.mat. To split over
%   processes, run WPC2_MONTE_CARLO on seeds(i:4:end) into part files and merge
%   them with WPR_MERGE (see experiments/wpc2 in analysis/consistency_wpc2.md).
root = add_project_paths();
for d = {'wpr', 'wpc', 'wpc2'}
    addpath(fullfile(root, 'experiments', d{1}));
end
p = params_default();
w = wpr_params(p);
c2 = wpc2_params(p, w);
rf = @(n) fullfile(root, 'results', ['wpc2_' n '.mat']);
run = nargin < 1 || ~strcmp(stage, 'summary');
spec = {'base', {'A1', 'H2', 'H4a', 'H4b', 'H5'}; 'H1', {'A1'}; 'H3', {'A1'}};
for i = 1:size(spec, 1)
    if run
        F.(spec{i, 1}) = wpc2_monte_carlo(p, w, c2, spec{i, 1}, spec{i, 2}, c2.seeds, rf(spec{i, 1}));
    else
        L = load(rf(spec{i, 1}));
        F.(spec{i, 1}) = L.res;
    end
end
S = wpc2_summary(F, c2);
if S.hc.run
    if run
        F.HC = wpc2_monte_carlo(p, w, c2, S.hc.scenario, {S.hc.est}, c2.seeds, rf('HC'));
    else
        L = load(rf('HC'));
        F.HC = L.res;
    end
    F.HC.est = strrep(S.hc.est, '+', '_');
    S = wpc2_summary(F, c2);
end
b = S.(S.best);
if run
    F.fresh = wpc2_monte_carlo(p, w, c2, b.scenario, {b.est}, c2.fresh_seeds, rf('fresh'), false);
else
    L = load(rf('fresh'));
    F.fresh = L.res;
end
F.fresh.est = strrep(b.est, '+', '_');
[S, txt] = wpc2_summary(F, c2, fullfile(root, 'results', 'wpc2_summary.md'));
fprintf('%s\n', txt);
end
