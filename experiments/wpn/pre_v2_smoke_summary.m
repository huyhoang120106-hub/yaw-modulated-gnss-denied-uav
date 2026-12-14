function S = pre_v2_smoke_summary()
%PRE_V2_SMOKE_SUMMARY Table of the pre-v2 smoke test (PRE_V2_SMOKE; analysis/pre_v2_check.md).
%   Per gyro drift level and W: median T_true, censored count (T_true = 121), median T_chi2,
%   median T_chi2/T_true, chi2 coverage P(T_true >= T_chi2) (definitions as
%   analysis/criterion_escape.md). Prints the table and writes results/pre_v2_smoke.mat.
root = add_project_paths();
addpath(fullfile(root, 'experiments', 'wpn'));
p = params_default();
n = wpn_params(p);
e = n.esc;
fprintf('| drift | W | N | T_true median | censored | T_chi2 median | median T_chi2/T_true | chi2 coverage |\n|---|---|---|---|---|---|---|---|\n');
tags = {'WORST', 'LOWER', 'WORST_head05', 'WORST_gnss_plan', 'WORST_qbg_old', 'WORST_v1'};
for dr = tags
    fs = dir(fullfile(root, 'results', sprintf('pre_v2_smoke_%s_part*.mat', dr{1})));
    if isempty(fs)
        continue;
    end
    R = struct([]);
    for i = 1:numel(fs)
        L = load(fullfile(root, 'results', fs(i).name));
        if isempty(R)
            R = L.runs;
        else
            R = [R, L.runs]; %#ok<AGROW>
        end
    end
    for W = e.W
        nr = numel(R);
        Tt = zeros(1, nr);
        Tc = zeros(1, nr);
        for i = 1:nr
            x = R(i).res.N2;
            err = sqrt(sum((x.x_true - x.x_hat).^2, 1));
            err(~isfinite(err)) = Inf;
            r95 = Inf(1, size(x.Ppp, 3));
            for j = 1:numel(r95)
                Pj = x.Ppp(:, :, j);
                if all(isfinite(Pj(:)))
                    r95(j) = sqrt(e.chi2_95*max(eig(Pj)));
                end
            end
            a = find(err > W/2, 1);
            b = find(r95 > W/2, 1);
            Tt(i) = 121;
            if ~isempty(a)
                Tt(i) = a - 1;
            end
            Tc(i) = 120;
            if ~isempty(b)
                Tc(i) = b - 1;
            end
        end
        S.(dr{1}).(sprintf('W%d', W)) = struct('seed', [R.seed], 'T_true', Tt, 'T_chi2', Tc);
        fprintf('| %s | %d m | %d | %.0f s | %d | %.0f s | %.2f | %.0f%% |\n', dr{1}, W, nr, median(Tt), sum(Tt > 120), ...
            median(Tc), median(Tc./Tt), 100*mean(Tt >= Tc));
    end
end
save(fullfile(root, 'results', 'pre_v2_smoke.mat'), 'S', '-v7');
end
