function R = check_c2(set, arm_frozen)
%CHECK_C2 Stage C2 (analysis/staged/err/C2_criteria.md): cruise-leg recalibration (S3) and the
%   E0-kd mechanism control (E0-cons, D2 x 1.3 / 1.5). CHECK_C2('dev'): ratios, k_d / wind entry
%   errors, the dev gate; saves the chosen arm to results/c2_choice.mat. CHECK_C2('confirm'): the
%   confirm rule on the frozen arm. Built from CHECK_C1. Uses WSR_HL.
root = add_project_paths();
switch set
    case 'dev'
        seeds = 92101:92140;
    case 'confirm'
        seeds = 94001:94040;
    otherwise
        seeds = set;        % numeric seeds: pipeline test
        set = 'smoke';
end
fl = 5;      % CHECK: L* floor (as R0 / E1 / P2)
Ws = [20 50];
arms = {'S1', 'S3', 'O1', 'O2', 'O3', 'S1kd', 'S3kd', 'S1c13', 'S1c15'};
suf = struct('std', '', 'kd', 'kd', 'cons13', 'c13', 'cons15', 'c15');
dg = {'psi_est', 'psi_course', 'vel', 'wind', 'ba'};
R = struct('set', set);
for cls = {'light', 'moderate'}
    c = cls{1};
    L = struct();
    E = struct();
    ninf = 0;
    for a = arms
        L.(a{1}) = NaN(numel(seeds), 2);
        E.(a{1}) = NaN(numel(seeds), numel(dg) + 2);
    end
    for is = 1:numel(seeds)
        for est = {'std', 'kd', 'cons13', 'cons15'}
            f = fullfile(root, 'results', 'p2', sprintf('c2%s_%s_%s_%d.mat', set, est{1}, c, seeds(is)));
            if strcmp(set, 'smoke')
                f = fullfile(root, 'results', 'p2', sprintf('c2smoke_%s_%s_%d.mat', est{1}, c, seeds(is)));
            end
            if ~exist(f, 'file')
                continue;
            end
            Z = load(f);
            if ~isfield(Z.r, 'mis') || (isfield(Z.r, 'infeasible') && Z.r.infeasible)
                ninf = ninf + 1;    % airspeed above va_max: no mission flown (as P2), dropped
                continue;
            end
            m = Z.r.mis;
            for nm = fieldnames(m).'
                a = nm{1};
                if ~any(strcmp(a, {'S1', 'S3', 'O1', 'O2', 'O3'}))
                    continue;
                end
                key = [a suf.(est{1})];
                if ~isfield(L, key)
                    continue;
                end
                x = m.(a);
                for iW = 1:2
                    if x(iW, 1).entered
                        L.(key)(is, iW) = max(x(iW, 1).Lc, fl);
                    end
                end
                er = x(2, 1).err;   % W 50 entry (the entry state does not depend on W beyond the hover point)
                if ~isempty(er)
                    v = cellfun(@(q) er.(q), dg);
                    E.(key)(is, :) = [v, er.kd(:).'];
                end
            end
        end
    end
    R.(c).L = L;
    R.(c).E = E;
    R.(c).n_infeasible = ninf;
    fprintf('\n== %s (%s), %d infeasible flight files dropped; median L*_cross W20 / W50 [m]:', c, set, ninf);
    for a = arms
        fprintf(' %s %.0f/%.0f', a{1}, nanmed(L.(a{1})(:, 1)), nanmed(L.(a{1})(:, 2)));
    end
    fprintf('\n');
    pr = {'S3', 'S1'; 'S3kd', 'S1kd'; 'S3kd', 'S1'; 'S1kd', 'S1'; 'S1c13', 'S1'; 'S1c15', 'S1'; ...
        'S1kd', 'S1c13'; 'S1kd', 'S1c15'; 'S3', 'S1kd'; 'O3', 'S1'; 'O1', 'S1'; 'O2', 'S1'};
    for k = 1:size(pr, 1)
        v = NaN(2, 5);
        for iW = 1:2
            a = L.(pr{k, 1})(:, iW);
            b = L.(pr{k, 2})(:, iW);
            ok = isfinite(a) & isfinite(b);
            if sum(ok) >= 2
                [p, ~, h, ci] = wsr_hl(log(a(ok)./b(ok)));
                v(iW, :) = [exp(h), exp(ci), p, sum(ok)];
            end
        end
        R.(c).cmp.([pr{k, 1} '_' pr{k, 2}]) = v;
        fprintf('  %-6s / %-5s: W20 HL %.2f [%.2f, %.2f] p %.3g (n %d) | W50 HL %.2f [%.2f, %.2f] p %.3g (n %d)\n', ...
            pr{k, 1}, pr{k, 2}, v(1, 1), v(1, 2), v(1, 3), v(1, 4), v(1, 5), v(2, 1), v(2, 2), v(2, 3), v(2, 4), v(2, 5));
    end
    % C2-3 k_d identifiability and C2-4 wind at the entry: S3 arms against S1 arms (paired, log ratio)
    ikd = numel(dg) + (1:2);
    iwd = find(strcmp(dg, 'wind'));
    ekd = @(A) sqrt(sum(A(:, ikd).^2, 2));
    d = log(ekd(E.S3kd)./ekd(E.S1kd));
    d = d(isfinite(d));
    [p, ~, h] = wsr_hl(d);
    R.(c).kd_err_S3kd_S1kd = [exp(h), p];
    fprintf('  C2-3 |k_d error| at entry, S3kd / S1kd: %.2f p %.3g (medians %.2f vs %.2f)\n', exp(h), p, ...
        nanmed(ekd(E.S3kd)), nanmed(ekd(E.S1kd)));
    d = log(E.S3(:, iwd)./E.S1(:, iwd));
    d = d(isfinite(d));
    [p, ~, h] = wsr_hl(d);
    R.(c).wind_err_S3_S1 = [exp(h), p];
    fprintf('  C2-4 wind error at entry, S3 / S1: %.2f p %.3g\n', exp(h), p);
    % headroom captured
    for a = {'S3', 'S1kd', 'S3kd', 'S1c13', 'S1c15'}
        for iW = 1:2
            g = log(L.O3(:, iW)./L.S1(:, iW));
            s = log(L.(a{1})(:, iW)./L.S1(:, iW));
            k = isfinite(g) & isfinite(s) & g > log(1.1);
            R.(c).headroom.(a{1})(iW) = nanmed(s(k)./g(k));
        end
        fprintf('  headroom captured by %-5s: W20 %.2f, W50 %.2f\n', a{1}, R.(c).headroom.(a{1}));
    end
    fprintf('  entry diagnostics (median): %s\n', strjoin([dg, {'kd_x', 'kd_y'}], ' / '));
    for a = {'S1', 'S3', 'S1kd', 'S3kd', 'S1c13', 'S1c15'}
        Ea = E.(a{1});
        fprintf('    %-5s %s\n', a{1}, mat2str(arrayfun(@(j) nanmed(Ea(:, j)), 1:size(Ea, 2)), 3));
    end
end
if strcmp(set, 'dev') || strcmp(set, 'smoke')
    cand = {'S3', 'S3kd', 'S1c13', 'S1c15'};
    sc = zeros(1, 4);
    okc = false(1, 4);
    for j = 1:4
        lo = [R.light.cmp.([cand{j} '_S1'])(:, 2); R.moderate.cmp.([cand{j} '_S1'])(:, 2)];
        hl = [R.light.cmp.([cand{j} '_S1'])(:, 1); R.moderate.cmp.([cand{j} '_S1'])(:, 1)];
        sc(j) = median(hl);
        okc(j) = all(lo > 1);
    end
    [~, jb] = max(sc);
    R.choice = cand{jb};
    R.gate = okc(jb);
    fprintf('\nC2-1 cruise leg (S3 / S1 lower bound > 1, both W, both classes): %s\n', ...
        pf(all([R.light.cmp.S3_S1(:, 2); R.moderate.cmp.S3_S1(:, 2)] > 1)));
    fprintf('C2-2 mechanism: S1kd / S1c15 HL %s (light) %s (moderate)\n', mat2str(R.light.cmp.S1kd_S1c15(:, 1).', 3), ...
        mat2str(R.moderate.cmp.S1kd_S1c15(:, 1).', 3));
    fprintf('Dev gate: best arm %s (median HL vs S1 %.2f): %s\n', R.choice, sc(jb), pf(R.gate));
    if strcmp(set, 'dev')
        choice = R.choice; %#ok<NASGU>
        gate = R.gate; %#ok<NASGU>
        save(fullfile(root, 'results', 'c2_choice.mat'), 'choice', 'gate', '-v7');
    end
else
    if nargin < 2
        S = load(fullfile(root, 'results', 'c2_choice.mat'));
        arm_frozen = S.choice;
    end
    okl = all(R.light.cmp.([arm_frozen '_S1'])(:, 2) > 1);
    okm = all(R.moderate.cmp.([arm_frozen '_S1'])(:, 2) > 1);
    if okl && okm
        R.verdict = 'CONFIRMED';
    elseif okl || okm
        R.verdict = 'PARTIAL';
    else
        R.verdict = 'NOT CONFIRMED';
    end
    fprintf('\nC2 confirm (%s vs S1): %s\n', arm_frozen, R.verdict);
end
save(fullfile(root, 'results', sprintf('c2_%s_summary.mat', set)), 'R', '-v7');
end

function m = nanmed(x)
% median over the finite entries (Octave 8 median has no 'omitnan'); NaN if none
x = x(isfinite(x));
if isempty(x)
    m = NaN;
else
    m = median(x);
end
end

function s = pf(ok)
if ok
    s = 'PASS';
else
    s = 'FAIL';
end
end
