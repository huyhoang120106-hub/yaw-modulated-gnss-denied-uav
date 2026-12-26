function R = check_e3()
%CHECK_E3 Stage E3 (analysis/staged/err/E3_criteria.md): E0-kd against E0-std on the E1b cases.
%   Rules E3-1 (repair), E3-2 (no harm), E3-3 (headline), E3-4 (drag alone), E3-5 (turbulence, sC).
root = add_project_paths();
seeds = 92101:92120;
Ws = [20 50];
fl = 5;      % CHECK: L* floor (as R0 / E1 / E1b)
cases = {'base', 'sig10', 'sig20', 'um30', 'up30', 'sh08', 'caloff'};
R = struct();
fprintf('%-6s | %-30s | %-30s | %-30s | %-30s\n', 'case', 'r_kd = kd sA / kd fixed', ...
    'headline kd sA / std fixed', 'no harm kd sA / std sA', 'drag alone kd fix / std fix');
for ic = 1:numel(cases)
    cn = cases{ic};
    L = struct('kf', NaN(20, 2), 'ks', NaN(20, 2), 'kc', NaN(20, 2), 'sf', NaN(20, 2), 'ss', NaN(20, 2));
    src = {'kf', ['e3' cn], 'fixed'; 'ks', ['e3' cn], 'sA'; 'kc', ['e3' cn], 'sC'; 'sf', ['e1b' cn], 'fixed'; ...
        'ss', ['e1b' cn], 'sA'};
    for is = 1:numel(seeds)
        for j = 1:size(src, 1)
            f = fullfile(root, 'results', 'err', sprintf('e1_%s_%s_%d.mat', src{j, 2}, src{j, 3}, seeds(is)));
            if exist(f, 'file')
                Z = load(f);
                if ~Z.r.infeasible
                    L.(src{j, 1})(is, :) = max([Z.r.mis.S0.Lc], fl);
                end
            end
        end
    end
    pr = {'ks', 'kf'; 'ks', 'sf'; 'ks', 'ss'; 'kf', 'sf'; 'kc', 'ks'; 'kc', 'kf'};
    out = cell(1, 4);
    for k = 1:size(pr, 1)
        a = L.(pr{k, 1});
        b = L.(pr{k, 2});
        ok = all(isfinite(a) & isfinite(b), 2);
        v = NaN(2, 4);
        for iW = 1:2
            if any(ok)
                [p, ~, h, ci] = wsr_hl(log(a(ok, iW)./b(ok, iW)));
                v(iW, :) = [exp(h), exp(ci), p];
            end
        end
        R.(cn).([pr{k, 1} '_' pr{k, 2}]) = v;
        R.(cn).n = sum(ok);
        if k <= 4
            out{k} = sprintf('%.2f [%.2f] / %.2f [%.2f]', v(1, 1), v(1, 2), v(2, 1), v(2, 2));
        end
    end
    fprintf('%-6s | %-30s | %-30s | %-30s | %-30s\n', cn, out{:});
end
fprintf('(entries: HL [lower 95 %% bound] at W 20 / W 50)\n');
for cn = {'um30', 'up30', 'sh08'}
    v = R.(cn{1}).ks_kf;
    fprintf('E3-1 repair %s: %s\n', cn{1}, pf(all(v(:, 2) > 1)));
end
v = R.base.ks_ss;
fprintf('E3-2 no harm in base (lower bound >= 0.90): %s\n', pf(all(v(:, 2) >= 0.90)));
for cn = {'base', 'sig10', 'sig20'}
    a = R.(cn{1}).kc_kf;
    b = R.(cn{1}).kc_ks;
    fprintf('E3-5 %s: r_kd sC %.2f [%.2f] / %.2f [%.2f]; sC / sA %.2f (p %.2g) / %.2f (p %.2g)\n', cn{1}, ...
        a(1, 1), a(1, 2), a(2, 1), a(2, 2), b(1, 1), b(1, 4), b(2, 1), b(2, 4));
end
save(fullfile(root, 'results', 'e3_summary.mat'), 'R', '-v7');
end

function s = pf(ok)
if ok
    s = 'PASS';
else
    s = 'FAIL';
end
end
