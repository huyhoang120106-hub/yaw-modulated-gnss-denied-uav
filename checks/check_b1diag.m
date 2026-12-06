function R = check_b1diag()
%CHECK_B1DIAG Stage B1-diag (analysis/staged/B1_diag_criteria.md). Per intervention X vs the
%   B1 linear filter L0 (same seeds, cell): Wilcoxon signed-rank on log(L_X / L_L0) (floor 5 m),
%   HL ratio + 95 % CI per W; "helps" = HL >= 1.10 and p < 0.05 at both W. Hypotheses: H1 = V1
%   helps in B1a light and B1e moderate; H2 = V2 helps in B1a light; H3 = V3 helps in B1b light.
%   Reported: X vs E0 (r), low / high airspeed halves, fraction of the A1b bound B_E0 (B1a).
root = add_project_paths();
fl = 5;
% id, X tag, class, L0 tag, E0 tag
D = {'V1', 'bd_nl_a', 'light', 'b1a_lin', 'a1d'; 'V1', 'bd_nl_a', 'moderate', 'b1a_lin', 'a1d'; ...
    'V1', 'bd_nl_b', 'light', 'b1b_lin', 'b1b_e0'; 'V1', 'bd_nl_e', 'moderate', 'b1e_lin', 'b1e_e0'; ...
    'V2', 'bd_loss_a', 'light', 'b1a_lin', 'a1d'; 'V3', 'bd_law_b', 'light', 'b1b_lin', 'b1b_e0'};
B = load(fullfile(root, 'results', 'a1b_summary.mat'));
B = B.R;
helps = false(size(D, 1), 1);
R = struct('D', {D}, 'res', []);
for k = 1:size(D, 1)
    F = dir(fullfile(root, 'results', 'p2', [D{k, 2} '_' D{k, 3} '_*.mat']));
    X = []; L0 = []; E = []; va = []; bnd = [];
    for i = 1:numel(F)
        A = load(fullfile(F(i).folder, F(i).name));
        if A.r.infeasible
            continue;
        end
        f0 = fullfile(F(i).folder, strrep(F(i).name, [D{k, 2} '_'], [D{k, 4} '_']));
        fe = fullfile(F(i).folder, strrep(F(i).name, [D{k, 2} '_'], [D{k, 5} '_']));
        if ~exist(f0, 'file') || ~exist(fe, 'file')
            continue;
        end
        Z = load(f0);
        Y = load(fe);
        j = numel(va) + 1;
        va(j) = A.r.airspeed; %#ok<AGROW>
        X(j, :) = [A.r.mis.S0.L_lin]; %#ok<AGROW>
        L0(j, :) = [Z.r.mis.S0.L_lin]; %#ok<AGROW>
        E(j, :) = [Y.r.mis.S0.Lc]; %#ok<AGROW>
        bnd(j, :) = NaN(1, 2); %#ok<AGROW>
        Q = B.(D{k, 3});
        ib = find(Q.seed == A.r.seed, 1);
        if strcmp(D{k, 4}, 'b1a_lin') && ~isempty(ib)
            bnd(j, :) = Q.BE(ib, :);
        end
    end
    lo = va < median(va);
    h = true;
    for iW = 1:2
        lr = log(max(X(:, iW), fl)./max(L0(:, iW), fl));
        [p, ~, hl, ci] = wsr(lr);
        re = log(max(X(:, iW), fl)./max(E(:, iW), fl));
        [pe, ~, hle] = wsr(re);
        ok = exp(hl) >= 1.10 && p < 0.05;
        h = h && ok;
        fprintf(['%s %-9s %-8s W %d (n %d): X %.0f m, L0 %.0f m, E0 %.0f m | X/L0 HL %.3f [%.3f, %.3f] p %.3g -> %s | ' ...
            'X/E0 median %.2f HL %.2f p %.2g | X/L0 low-va %.2f high-va %.2f | X/B_E0 %.2f (L0 %.2f)\n'], ...
            D{k, 1}, D{k, 2}, D{k, 3}, 20 + 30*(iW - 1), numel(va), median(X(:, iW)), median(L0(:, iW)), ...
            median(E(:, iW)), exp(hl), exp(ci(1)), exp(ci(2)), p, yn(ok), median(exp(re)), exp(hle), pe, ...
            exp(median(lr(lo))), exp(median(lr(~lo))), median(X(:, iW)./bnd(:, iW)), median(L0(:, iW)./bnd(:, iW)));
        R.res = [R.res; struct('id', D{k, 1}, 'tag', D{k, 2}, 'cls', D{k, 3}, 'W', 20 + 30*(iW - 1), ...
            'hl', exp(hl), 'p', p, 'helps', ok, 'r_e0', median(exp(re)), 'p_e0', pe)];
    end
    helps(k) = h;
end
R.H1 = helps(1) && helps(4);
R.H2 = helps(5);
R.H3 = helps(6);
fprintf('\nH1 nonlinearity (V1 helps in B1a light and B1e moderate): %s\n', yn(R.H1));
fprintf('H2 stale operating point (V2 helps in B1a light): %s\n', yn(R.H2));
fprintf('H3 drag law (V3, oracle, helps in B1b light): %s\n', yn(R.H3));
save(fullfile(root, 'results', 'b1diag_summary.mat'), 'R', '-v7');
end

function s = yn(b)
if b
    s = 'SUPPORTED';
else
    s = 'not supported';
end
end

function [p, n, hl, ci] = wsr(d)
% Wilcoxon signed-rank test (two-sided) on d, zeros dropped; Hodges-Lehmann estimate and
% 95 % CI from the Walsh averages (as CHECK_B1).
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

