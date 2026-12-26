function R = check_b3e()
%CHECK_B3E Stage B3e (analysis/staged/B3e_criteria.md): measured 3D turbulence. Paired r = L*_Lg /
%   L*_E0 per cell x W (median >= 1.10, p < 0.05; R2 needs >= 15 pairs); Dryden-based PCRB-3D
%   validity (PIT of both filters) in every cell; window kurtosis and sigma_w / sigma_u.
root = add_project_paths();
Ws = [20 50];
fl = 5;
cells = {'r0', 'light_r'; 'r1', 'moderate_r'; 'r2', 'strong_r'};
R = struct('res', []);
c1ok = true;
for k = 1:size(cells, 1)
    F = dir(fullfile(root, 'results', 'p3', sprintf('b3e_%s_e0_%s_*.mat', cells{k, :})));
    Le = []; Lg = []; va = []; ae = []; tr = []; ws = []; ninf = 0;
    for i = 1:numel(F)
        A = load(fullfile(F(i).folder, F(i).name));
        if A.r.infeasible
            ninf = ninf + 1;
            continue;
        end
        fg = fullfile(F(i).folder, strrep(F(i).name, '_e0_', '_lg_'));
        if ~exist(fg, 'file')
            continue;
        end
        B = load(fg);
        j = size(Le, 1) + 1;
        Le(j, :) = A.r.L_e0; %#ok<AGROW>
        Lg(j, :) = B.r.L_lg; %#ok<AGROW>
        va(j) = A.r.airspeed; %#ok<AGROW>
        ae(j, :) = [A.r.alt_err, B.r.alt_err]; %#ok<AGROW>
        tr(j, :) = [A.r.tilt_rms, B.r.tilt_rms]; %#ok<AGROW>
        ws(j, :) = [A.r.wind_source.sw_su, A.r.wind_source.kurt(:).']; %#ok<AGROW>
    end
    n = size(Le, 1);
    if n == 0
        fprintf('%s %s: no pairs\n', cells{k, :});
        continue;
    end
    lo = va < median(va);
    for iW = 1:2
        lr = log(max(Lg(:, iW), fl)./max(Le(:, iW), fl));
        [p, ~, hl, ci] = wsr(lr);
        mr = median(exp(lr));
        pass = mr >= 1.10 && p < 0.05 && ~(strcmp(cells{k, 1}, 'r2') && n < 15);
        c1ok = c1ok && pass;
        fprintf(['%-3s %-8s W %d (n %d, %d infeasible): Lg %.0f m, E0 %.0f m | median r %.3f HL %.3f [%.3f, %.3f] ' ...
            'p %.3g -> %s | low-va %.2f high-va %.2f\n'], cells{k, :}, Ws(iW), n, ninf, median(Lg(:, iW)), ...
            median(Le(:, iW)), mr, exp(hl), exp(ci(1)), exp(ci(2)), p, ifs(pass, 'PASS', 'FAIL'), ...
            exp(median(lr(lo))), exp(median(lr(~lo))));
        R.res = [R.res; struct('cell', cells{k, 1}, 'cls', cells{k, 2}, 'W', Ws(iW), 'n', n, 'lg', median(Lg(:, iW)), ...
            'e0', median(Le(:, iW)), 'med_r', mr, 'p', p, 'pass', pass)];
    end
    fprintf('    altitude error after t_loss (median of run medians): E0 %.2f m, Lg run %.2f m; tilt RMS %.1f / %.1f deg\n', ...
        median(ae(:, 1)), median(ae(:, 2)), median(tr(:, 1))*180/pi, median(tr(:, 2))*180/pi);
    fprintf('    windows: sigma_w/sigma_u median %.2f; kurtosis of 1-s increments n/e/d %.1f %.1f %.1f (Gaussian 3)\n', median(ws, 1));
end
R.c1 = c1ok;
fprintf('\nB3e gain (every cell x W): %s\n', ifs(c1ok, 'PASS', 'FAIL'));
% bound consistency on C1
for cc = {'r0', 'light_r'; 'r1', 'moderate_r'; 'r2', 'strong_r'}.'
    cls = cc(2);
    F = dir(fullfile(root, 'results', 'p3b', ['b3e_' cc{1} '_e0_' cls{1} '_*.mat']));
    U = []; Q = [];
    for i = 1:numel(F)
        Y = load(fullfile(F(i).folder, F(i).name));
        b = Y.R;
        A = load(fullfile(root, 'results', 'p3', F(i).name));
        fg = fullfile(root, 'results', 'p3', strrep(F(i).name, '_e0_', '_lg_'));
        if ~exist(fg, 'file')
            continue;
        end
        B = load(fg);
        j = size(U, 1) + 1;
        for iW = 1:2
            U(j, iW, 1) = mean(b.v*b.B3.T(iW, :) < A.r.L_e0(iW)); %#ok<AGROW>
            U(j, iW, 2) = mean(b.v*b.B3.T(iW, :) < B.r.L_lg(iW)); %#ok<AGROW>
            Q(j, iW, :) = [A.r.L_e0(iW), B.r.L_lg(iW)]/b.B3.Lmed(iW); %#ok<AGROW>
        end
    end
    if isempty(U)
        continue;
    end
    for iW = 1:2
        for fi = 1:2
            u = U(:, iW, fi);
            pv = sign_p(u);
            viol = median(u) > 0.5 && pv < 0.05;
            fprintf('bound %-10s W %d %s: /B3D %.2f, u %.2f (p %.2g) -> %s\n', cls{1}, Ws(iW), ifs(fi == 1, 'E0', 'Lg'), ...
                median(Q(:, iW, fi)), median(u), pv, ifs(viol, 'VIOLATED', 'ok'));
        end
    end
end
save(fullfile(root, 'results', 'b3e_summary.mat'), 'R', '-v7');
end

function s = ifs(b, a, c)
if b
    s = a;
else
    s = c;
end
end

function p = sign_p(u)
k = sum(u > 0.5);
m = sum(u ~= 0.5);
if m == 0
    p = 1;
    return;
end
q = min(k, m - k);
p = min(1, 2*sum(arrayfun(@(i) nchoosek(m, i), 0:q))/2^m);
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

