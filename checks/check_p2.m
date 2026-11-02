function S = check_p2(tag)
%CHECK_P2 Stage P2 statistics and PASS(C) (analysis/staged/P2_criteria.md).
%   S = CHECK_P2(tag) reads results/p2/<tag>_<cls>_<seed>.mat (P2_RUN), cls light / moderate,
%   and prints per cell (class x W x T_cal) and L* type (cross, return):
%   - main: r = L*(S2)/L*(S1) per seed (floors: L*_cross v x 1 s, L*_return 2 m), median r,
%     Wilcoxon signed-rank on log r (two-sided; exact null distribution without ties, normal
%     approximation with tie correction otherwise; zeros dropped), Hodges-Lehmann estimate of
%     the log ratio with its 95 % CI (exp of it shown);
%   - secondary: median L*(S2)/L*(O3), /L*(O1), /L*(O2), L*(S1)/L*(S0) with 95 % percentile
%     bootstrap CIs (2000 resamples, RAND_STREAM(1));
%   - counts: infeasible, not entered, L* = 0, censored; entry errors (wind, tilt, b_a).
%   PASS(C) on T_cal = 40 s: every class x W and both L* types with median r > 1 and p < 0.05.
%   Writes results/p2_<tag>_summary.mat.
if nargin < 1
    tag = 'main';
end
root = add_project_paths();
B = 2000;
rs = rand_stream(1);
cls = {'light', 'moderate'};
typ = {'Lc', 'Lr'};
S = struct('tag', tag, 'cells', struct([]));
pass = true;
nm_sec = {'O3', 'O1', 'O2'};
for ic = 1:2
    F = dir(fullfile(root, 'results', 'p2', sprintf('%s_%s_*.mat', tag, cls{ic})));
    if isempty(F)
        fprintf('%s: no file\n', cls{ic});
        pass = false;
        continue;
    end
    R = cell(numel(F), 1);
    for i = 1:numel(F)
        L = load(fullfile(F(i).folder, F(i).name));
        R{i} = L.r;
    end
    inf_ = cellfun(@(x) x.infeasible, R);
    R = R(~inf_);
    M = R{1}.cfg;
    fprintf('\n=== %s: %d seeds, %d infeasible (airspeed > %.1f m/s)\n', cls{ic}, numel(F), sum(inf_), M.va_max);
    U = stream_rand(rs, numel(R), B);
    idx = min(numel(R), floor(U*numel(R)) + 1);
    for iW = 1:numel(M.W)
        for it = 1:numel(M.T_cal)
            for ty = 1:2
                fl = [M.v*1, M.tol];
                fl = fl(ty);
                get = @(nm) cellfun(@(x) val(x.mis, nm, iW, it, typ{ty}), R);
                L0 = get('S0'); L1 = get('S1'); L2 = get('S2');
                O = struct('O1', get('O1'), 'O2', get('O2'), 'O3', get('O3'));
                ent = cellfun(@(x) x.mis.S1(iW, it).entered && x.mis.S2(iW, it).entered, R);
                lr = log(max(L2(ent), fl)./max(L1(ent), fl));
                [p, nz, hl, hci] = wsr(lr);
                c = struct('cls', cls{ic}, 'W', M.W(iW), 'T_cal', M.T_cal(it), 'type', typ{ty}, ...
                    'n', sum(ent), 'n_nonzero', nz, 'med_r', median(exp(lr)), 'p', p, ...
                    'hl', exp(hl), 'hl_ci', exp(hci), ...
                    'med', struct('S0', median(L0), 'S1', median(L1), 'S2', median(L2), 'O1', median(O.O1), ...
                    'O2', median(O.O2), 'O3', median(O.O3)), ...
                    'zeros', struct('S1', sum(L1(ent) <= 0), 'S2', sum(L2(ent) <= 0), 'O3', sum(O.O3(ent) <= 0)), ...
                    'not_entered', sum(~ent), 'L', struct('S0', L0, 'S1', L1, 'S2', L2, 'O1', O.O1, 'O2', O.O2, 'O3', O.O3));
                for k = 1:3
                    q = max(L2, fl)./max(O.(nm_sec{k}), fl);
                    c.(['S2_' nm_sec{k}]) = boot_med(q, idx, B);
                end
                c.S1_S0 = boot_med(max(L1, fl)./max(L0, fl), idx, B);
                ok = c.med_r > 1 && p < 0.05;
                if M.T_cal(it) == 40
                    pass = pass && ok;
                end
                fprintf(['%s W %2d T_cal %2d %s: median L* S0 %.0f S1 %.0f S2 %.0f O1 %.0f O2 %.0f O3 %.0f m | ' ...
                    'S2/S1 median %.3f, HL %.3f [%.3f, %.3f], p %.3g (n %d, nonzero %d) %s | S2/O3 %.2f [%.2f, %.2f] | ' ...
                    'S1/S0 %.2f | zeros S1 %d S2 %d\n'], cls{ic}, M.W(iW), M.T_cal(it), typ{ty}, c.med.S0, c.med.S1, ...
                    c.med.S2, c.med.O1, c.med.O2, c.med.O3, c.med_r, c.hl, c.hl_ci, p, c.n, nz, ...
                    ternary(ok, 'ok', 'no'), c.S2_O3(1), c.S2_O3(2), c.S2_O3(3), c.S1_S0(1), c.zeros.S1, c.zeros.S2);
                if isempty(S.cells)
                    S.cells = c;
                else
                    S.cells(end + 1) = c;
                end
            end
            e1 = cellfun(@(x) x.mis.S1(iW, it).err, R);
            e2 = cellfun(@(x) x.mis.S2(iW, it).err, R);
            fprintf('   entry errors (median) S1 / S2: wind %.2f / %.2f m/s, tilt %.2f / %.2f mrad, b_a %.3f / %.3f m/s^2\n', ...
                median([e1.wind]), median([e2.wind]), 1e3*median([e1.tilt]), 1e3*median([e2.tilt]), ...
                median([e1.ba]), median([e2.ba]));
        end
    end
end
S.pass = pass;
save(fullfile(root, 'results', sprintf('p2_%s_summary.mat', tag)), 'S', '-v7');
fprintf('\nPASS(C) (T_cal = 40 s, every class x W, both L*): %s\n', ternary(pass, 'PASS', 'FAIL'));
end

function y = val(m, nm, iW, it, ty)
if strcmp(nm, 'S0')
    x = m.S0(iW);
else
    x = m.(nm)(iW, it);
end
y = x.(ty);
end

function q = boot_med(x, idx, B)
b = zeros(1, B);
for k = 1:B
    b(k) = median(x(idx(:, k)));
end
b = sort(b);
q = [median(x), b(round(0.025*B)), b(round(0.975*B))];
end

function [p, n, hl, ci] = wsr(d)
% Wilcoxon signed-rank test (two-sided) on d, zeros dropped; Hodges-Lehmann estimate and
% 95 % CI from the Walsh averages. Exact null distribution if the |d| have no ties, else the
% normal approximation with tie correction.
d = d(:);
d = d(d ~= 0);
n = numel(d);
hl = NaN;
ci = [NaN NaN];
p = NaN;
if n == 0
    return;
end
[~, o] = sort(abs(d));
rk = zeros(n, 1);
rk(o) = 1:n;
a = abs(d);
u = unique(a);
ties = numel(u) < n;
for j = 1:numel(u)                  % mid-ranks
    k = a == u(j);
    rk(k) = mean(rk(k));
end
Wp = sum(rk(d > 0));
[Ii, Jj] = meshgrid(1:n);
wa = (d(Ii(Ii <= Jj)) + d(Jj(Ii <= Jj)))/2;
wa = sort(wa);
hl = median(wa);
N = numel(wa);
if ~ties
    % exact distribution of W+ by dynamic programming over the ranks 1..n
    f = zeros(1, n*(n + 1)/2 + 1);
    f(1) = 1;
    for k = 1:n
        f(k + 1:end) = f(k + 1:end) + f(1:end - k);
    end
    f = f/2^n;
    cdf = cumsum(f);
    w = round(Wp);
    pl = cdf(w + 1);
    c0 = [0, cdf];
    pu = 1 - c0(w + 1);
    p = min(1, 2*min(pl, pu));
    kc = find(cdf > 0.025, 1) - 1;  % critical value: P(W+ <= kc - 1) <= 0.025
    kc = max(kc, 1);
    if kc <= N
        ci = [wa(kc), wa(N - kc + 1)];
    end
else
    mu = n*(n + 1)/4;
    t = arrayfun(@(x) sum(a == x), u);
    sg = sqrt(n*(n + 1)*(2*n + 1)/24 - sum(t.^3 - t)/48);
    z = (Wp - mu)/sg;
    p = erfc(abs(z)/sqrt(2));
    kc = max(1, floor(mu - 1.959963984540054*sqrt(n*(n + 1)*(2*n + 1)/24)));
    if kc <= N
        ci = [wa(kc), wa(N - kc + 1)];
    end
end
end

function s = ternary(b, x, y)
if b
    s = x;
else
    s = y;
end
end
