function R = check_c3()
%CHECK_C3 Stage C3 (analysis/staged/err/C3_criteria.md): where O1's wind headroom lies. Per class
%   and W, HL [95 % CI] of O1 / O1m / O1g / O3 against S1; the mean share of O1's log gain; and a
%   reproducibility check of S1 / O1 / O3 against C1 dev (same seeds, same code path). Uses WSR_HL.
root = add_project_paths();
seeds = 92101:92140;
fl = 5;      % CHECK: L* floor (as C1)
arms = {'S1', 'O1', 'O1m', 'O1g', 'O2', 'O3'};
R = struct();
for cls = {'light', 'moderate'}
    c = cls{1};
    L = struct();
    for a = arms
        L.(a{1}) = NaN(numel(seeds), 2);
    end
    L1 = NaN(numel(seeds), 2, 3);    % C1 dev S1 / O1 / O3 for the reproducibility check
    for is = 1:numel(seeds)
        f = fullfile(root, 'results', 'p2', sprintf('c3dev_std_%s_%d.mat', c, seeds(is)));
        if ~exist(f, 'file')
            continue;
        end
        Z = load(f);
        if ~isfield(Z.r, 'mis')
            continue;        % infeasible (as C1)
        end
        for a = arms
            x = Z.r.mis.(a{1});
            for iW = 1:2
                if x(iW, 1).entered
                    L.(a{1})(is, iW) = max(x(iW, 1).Lc, fl);
                end
            end
        end
        g = fullfile(root, 'results', 'p2', sprintf('c1dev_std_%s_%d.mat', c, seeds(is)));
        if exist(g, 'file')
            Y = load(g);
            if isfield(Y.r, 'mis')
                nm = {'S1', 'O1', 'O3'};
                for j = 1:3
                    L1(is, :, j) = max([Y.r.mis.(nm{j})(:, 1).Lc], fl);
                end
            end
        end
    end
    R.(c).L = L;
    dmax = 0;
    nm = {'S1', 'O1', 'O3'};
    for j = 1:3
        d = abs(L.(nm{j}) - L1(:, :, j));
        dmax = max([dmax; d(isfinite(d))]);
    end
    fprintf('\n== %s: reproducibility vs C1 dev (S1, O1, O3): max |dL*| %.3g m\n', c, dmax);
    for a = {'O1', 'O1m', 'O1g', 'O2', 'O3'}
        v = NaN(2, 4);
        for iW = 1:2
            ok = isfinite(L.(a{1})(:, iW)) & isfinite(L.S1(:, iW));
            [p, ~, h, ci] = wsr_hl(log(L.(a{1})(ok, iW)./L.S1(ok, iW)));
            v(iW, :) = [exp(h), exp(ci), p];
        end
        R.(c).cmp.(a{1}) = v;
        fprintf('  %-4s / S1: W20 HL %.2f [%.2f, %.2f] p %.3g | W50 HL %.2f [%.2f, %.2f] p %.3g\n', a{1}, v(1, :), v(2, :));
    end
    for iW = 1:2
        g = log(L.O1(:, iW)./L.S1(:, iW));
        m = log(L.O1m(:, iW)./L.S1(:, iW));
        k = isfinite(g) & isfinite(m) & g > log(1.1);
        x = m(k)./g(k);
        R.(c).mean_share(iW) = median(x);
        R.(c).n_share(iW) = sum(k);
    end
    fprintf('  mean share of O1''s log gain (seeds with O1 / S1 > 1.1): W20 %.2f (n %d), W50 %.2f (n %d)\n', ...
        R.(c).mean_share(1), R.(c).n_share(1), R.(c).mean_share(2), R.(c).n_share(2));
end
sh = [R.light.mean_share, R.moderate.mean_share];
if all(sh < 1/3)
    R.verdict = 'gust-limited (the wind headroom is not reachable by mean-wind calibration)';
elseif all(sh > 2/3)
    R.verdict = 'mean-limited (a better mean-wind calibration could reach it)';
else
    R.verdict = 'mixed';
end
fprintf('\nC3 verdict: %s\n', R.verdict);
save(fullfile(root, 'results', 'c3_summary.mat'), 'R', '-v7');
end
