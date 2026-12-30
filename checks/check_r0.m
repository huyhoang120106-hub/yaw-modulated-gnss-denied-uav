function R = check_r0()
%CHECK_R0 Stage R0 (analysis/staged/err/R0_criteria.md): r = L*_sweep / L*_fixed per seed (floor
%   5 m), Wilcoxon signed-rank on log r, HL + 95 % CI, per cell and pooled over the sigma_u = 0
%   cells. GO: pooled sigma 0 median r >= 1.5 and p < 0.05 at both W; weak: >= 1.10; else NO-GO.
root = add_project_paths();
Ws = [20 50];
fl = 5;
R = struct('cells', []);
P0 = [];
for s = [2 5]
    for sg = [0 0.5]
        for dT = [2 5]
            base = sprintf('r0_s%d_g%02d_T%d_', s, round(10*sg), dT);
            F = dir(fullfile(root, 'results', 'err', [base 'fixed_*.mat']));
            lr = [];
            Lf = [];
            Ls = [];
            for i = 1:numel(F)
                A = load(fullfile(F(i).folder, F(i).name));
                fs = fullfile(F(i).folder, strrep(F(i).name, '_fixed_', '_sweep_'));
                if A.r.infeasible || ~exist(fs, 'file')
                    continue;
                end
                B = load(fs);
                a = [A.r.mis.S0.Lc];
                b = [B.r.mis.S0.Lc];
                Lf(end + 1, :) = a; %#ok<AGROW>
                Ls(end + 1, :) = b; %#ok<AGROW>
                lr(end + 1, :) = log(max(b, fl)./max(a, fl)); %#ok<AGROW>
            end
            if sg == 0
                P0 = [P0; lr]; %#ok<AGROW>
            end
            for iW = 1:2
                [p, ~, hl, ci] = wsr(lr(:, iW));
                fprintf('s %d m/s sigma %.1f dT %d W %d (n %d): fixed %.0f m, sweep %.0f m | median r %.2f HL %.2f [%.2f, %.2f] p %.3g\n', ...
                    s, sg, dT, Ws(iW), size(lr, 1), median(Lf(:, iW)), median(Ls(:, iW)), exp(median(lr(:, iW))), ...
                    exp(hl), exp(ci(1)), exp(ci(2)), p);
                R.cells = [R.cells; struct('s', s, 'sigma', sg, 'dT', dT, 'W', Ws(iW), 'n', size(lr, 1), ...
                    'fixed', median(Lf(:, iW)), 'sweep', median(Ls(:, iW)), 'med_r', exp(median(lr(:, iW))), 'p', p)];
            end
        end
    end
end
go = true;
weak = true;
for iW = 1:2
    [p, ~, hl, ci] = wsr(P0(:, iW));
    m = exp(median(P0(:, iW)));
    fprintf('POOLED sigma 0, W %d (n %d): median r %.2f HL %.2f [%.2f, %.2f] p %.3g\n', Ws(iW), size(P0, 1), m, exp(hl), ...
        exp(ci(1)), exp(ci(2)), p);
    go = go && m >= 1.5 && p < 0.05;
    weak = weak && m >= 1.10 && p < 0.05;
end
if go
    R.verdict = 'GO';
elseif weak
    R.verdict = 'weak';
else
    R.verdict = 'NO-GO';
end
fprintf('\nR0: %s\n', R.verdict);
save(fullfile(root, 'results', 'r0_summary.mat'), 'R', '-v7');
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

