function R = check_e1b()
%CHECK_E1B Stage E1b (analysis/staged/err/E1b_criteria.md): per case r = L*_sA / L*_fixed (floor
%   5 m), HL [95 % CI], Wilcoxon p at W 20 / 50; gain kept / weak / broken; paired drop from base;
%   sigma_u threshold. Uses WSR_HL (checks/).
root = add_project_paths();
addpath(fullfile(root, 'experiments', 'p2'));
C = e1b_cases();
seeds = 92101:92120;
Ws = [20 50];
fl = 5;      % CHECK: L* floor (as R0 / E1)
lr = NaN(numel(seeds), 2, numel(C));
Lf = NaN(numel(seeds), 2, numel(C));
for ic = 1:numel(C)
    for is = 1:numel(seeds)
        fa = fullfile(root, 'results', 'err', sprintf('e1_e1b%s_fixed_%d.mat', C(ic).name, seeds(is)));
        fb = strrep(fa, '_fixed_', '_sA_');
        if ~exist(fa, 'file') || ~exist(fb, 'file')
            continue;
        end
        A = load(fa);
        B = load(fb);
        if A.r.infeasible || B.r.infeasible
            continue;
        end
        a = max([A.r.mis.S0.Lc], fl);
        Lf(is, :, ic) = a;
        lr(is, :, ic) = log(max([B.r.mis.S0.Lc], fl)./a);
    end
end
R = struct('cases', {{C.name}}, 'lr', lr, 'Lf', Lf);
verdict = cell(1, numel(C));
fprintf('%-7s %3s | %-38s | %-38s | drop vs base p | verdict\n', 'case', 'n', 'W 20: fixed L*, HL r [CI] p', 'W 50');
for ic = 1:numel(C)
    ok = all(isfinite(lr(:, :, ic)), 2);
    if ~any(ok)
        fprintf('%-7s   0 | no data\n', C(ic).name);
        verdict{ic} = 'no data';
        R.hl(ic, :) = NaN;
        R.lo(ic, :) = NaN;
        R.p(ic, :) = NaN;
        R.p_drop(ic, :) = NaN;
        continue;
    end
    s = cell(1, 2);
    lo = zeros(1, 2);
    hl = zeros(1, 2);
    p = zeros(1, 2);
    pd = NaN(1, 2);
    for iW = 1:2
        [p(iW), ~, h, ci] = wsr_hl(lr(ok, iW, ic));
        hl(iW) = exp(h);
        lo(iW) = exp(ci(1));
        s{iW} = sprintf('%4.0f m, %.2f [%.2f, %.2f] p %.3g', median(Lf(ok, iW, ic)), hl(iW), lo(iW), exp(ci(2)), p(iW));
        k = ok & all(isfinite(lr(:, :, 1)), 2);
        if ic > 1 && any(k)
            pd(iW) = wsr_hl(lr(k, iW, ic) - lr(k, iW, 1));
        end
    end
    if all(lo > 1)
        verdict{ic} = 'KEPT';
    elseif any(hl > 1 & p < 0.05)
        verdict{ic} = 'weak';
    else
        verdict{ic} = 'BROKEN';
    end
    fprintf('%-7s %3d | %-38s | %-38s | %s | %s\n', C(ic).name, sum(ok), s{1}, s{2}, mat2str(pd, 2), verdict{ic});
    R.hl(ic, :) = hl;
    R.lo(ic, :) = lo;
    R.p(ic, :) = p;
    R.p_drop(ic, :) = pd;
end
R.verdict = verdict;
lev = {'base', 'sig05', 'sig10', 'sig20'};
sv = [0 0.05 0.10 0.20];
thr = NaN;
for j = 1:numel(lev)
    if strcmp(verdict{strcmp({C.name}, lev{j})}, 'KEPT')
        thr = sv(j);
    end
end
R.sigma_threshold = thr;
fprintf('sigma_u threshold (largest level with the gain kept): %s m/s (Fisher estimate 0.25-0.30)\n', num2str(thr));
save(fullfile(root, 'results', 'e1b_summary.mat'), 'R', '-v7');
end
