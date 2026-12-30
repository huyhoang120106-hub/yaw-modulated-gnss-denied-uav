function R = check_c1(set, arm_frozen)
%CHECK_C1 Stage C1 (analysis/staged/err/C1_criteria.md): return - recalibrate - re-enter.
%   CHECK_C1('dev'): rules C1-1..C1-5, entry diagnostics, the dev gate; saves the chosen arm to
%   results/c1_choice.mat. CHECK_C1('confirm'): the confirm rule on the frozen arm (read from
%   results/c1_choice.mat, or arm_frozen). Uses WSR_HL.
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
arms = {'S1', 'S2', 'S2H', 'S2R', 'O1', 'O2', 'O3', 'S1kd', 'S2Rkd'};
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
        for est = {'std', 'kd'}
            f = fullfile(root, 'results', 'p2', sprintf('c1%s_%s_%s_%d.mat', set, est{1}, c, seeds(is)));
            if strcmp(set, 'smoke')
                f = fullfile(root, 'results', 'p2', sprintf('c1smoke_%s_%s_%d.mat', est{1}, c, seeds(is)));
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
                if ~any(strcmp(a, {'S1', 'S2', 'S2H', 'S2R', 'O1', 'O2', 'O3'}))
                    continue;
                end
                key = a;
                if strcmp(est{1}, 'kd')
                    key = [a 'kd'];
                end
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
    pr = {'S2R', 'S1'; 'S2', 'S1'; 'S2H', 'S2'; 'S2R', 'S2H'; 'S1kd', 'S1'; 'S2Rkd', 'S2R'; 'S2Rkd', 'S1kd'; ...
        'S2Rkd', 'S1'; 'O3', 'S1'; 'O1', 'S1'; 'O2', 'S1'};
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
    % interaction: log(S2Rkd / S1kd) - log(S2R / S1)
    for iW = 1:2
        d = log(L.S2Rkd(:, iW)./L.S1kd(:, iW)) - log(L.S2R(:, iW)./L.S1(:, iW));
        d = d(isfinite(d));
        [p, ~, h] = wsr_hl(d);
        R.(c).interaction(iW, :) = [exp(h), p];
        fprintf('  interaction (sweep x kd) W %d: ratio %.2f p %.3g\n', Ws(iW), exp(h), p);
    end
    % headroom captured
    for a = {'S2R', 'S1kd', 'S2Rkd'}
        for iW = 1:2
            g = log(L.O3(:, iW)./L.S1(:, iW));
            s = log(L.(a{1})(:, iW)./L.S1(:, iW));
            k = isfinite(g) & isfinite(s) & g > log(1.1);
            R.(c).headroom.(a{1})(iW) = nanmed(s(k)./g(k));
        end
        fprintf('  headroom captured by %-5s: W20 %.2f, W50 %.2f\n', a{1}, R.(c).headroom.(a{1}));
    end
    fprintf('  entry diagnostics (median): %s\n', strjoin([dg, {'kd_x', 'kd_y'}], ' / '));
    for a = {'S1', 'S2', 'S2H', 'S2R', 'S1kd', 'S2Rkd'}
        Ea = E.(a{1});
        fprintf('    %-5s %s\n', a{1}, mat2str(arrayfun(@(j) nanmed(Ea(:, j)), 1:size(Ea, 2)), 3));
    end
end
if strcmp(set, 'dev') || strcmp(set, 'smoke')
    cand = {'S2R', 'S1kd', 'S2Rkd'};
    sc = zeros(1, 3);
    okc = false(1, 3);
    for j = 1:3
        lo = [R.light.cmp.([cand{j} '_S1'])(:, 2); R.moderate.cmp.([cand{j} '_S1'])(:, 2)];
        hl = [R.light.cmp.([cand{j} '_S1'])(:, 1); R.moderate.cmp.([cand{j} '_S1'])(:, 1)];
        sc(j) = median(hl);
        okc(j) = all(lo > 1);
    end
    [~, jb] = max(sc);
    R.choice = cand{jb};
    R.gate = okc(jb);
    fprintf('\nC1-1 procedure fix (S2R / S1 lower bound > 1, both W, both classes): %s\n', ...
        pf(all([R.light.cmp.S2R_S1(:, 2); R.moderate.cmp.S2R_S1(:, 2)] > 1)));
    fprintf('Dev gate: best arm %s (median HL vs S1 %.2f): %s\n', R.choice, sc(jb), pf(R.gate));
    if strcmp(set, 'dev')
        choice = R.choice; %#ok<NASGU>
        gate = R.gate; %#ok<NASGU>
        save(fullfile(root, 'results', 'c1_choice.mat'), 'choice', 'gate', '-v7');
    end
else
    if nargin < 2
        S = load(fullfile(root, 'results', 'c1_choice.mat'));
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
    fprintf('\nC1 confirm (%s vs S1): %s\n', arm_frozen, R.verdict);
end
save(fullfile(root, 'results', sprintf('c1_%s_summary.mat', set)), 'R', '-v7');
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
