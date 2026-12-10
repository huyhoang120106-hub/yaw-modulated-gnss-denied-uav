function R = check_b1h()
%CHECK_B1H Stage B1h (analysis/staged/B1h_criteria.md): H1 bound misprediction B_ass / B_true
%   (P1 L->Q, P2 Q->L, P3 T_med->Q, P4 T_med->L), H2 / H3 PIT validity of B_true / B_ass for E0
%   and Lg, H4 gaps, H5 the B1g failure cell, GS strong-wind gain.
root = add_project_paths();
Ws = [20 50];
fl = 5;
D = dir(fullfile(root, 'results', 'b1h', '*.mat'));
S = struct('truth', {}, 'cls', {}, 'seed', {}, 'va', {}, 'Bt', {}, 'Bq', {}, 'Bl', {}, 'Mq', {}, 'Ml', {}, ...
    'e0', {}, 'lg', {}, 'v', {});
for i = 1:numel(D)
    Z = load(fullfile(D(i).folder, D(i).name));
    X = Z.R;
    fe = fullfile(root, 'results', 'p2', sprintf('g_%s_e0_%s_%d.mat', X.truth, X.cls, X.seed));
    fg = fullfile(root, 'results', 'p2', sprintf('g_%s_lg_%s_%d.mat', X.truth, X.cls, X.seed));
    if ~exist(fg, 'file')
        continue;
    end
    E = load(fe);
    G = load(fg);
    S(end + 1) = struct('truth', X.truth, 'cls', X.cls, 'seed', X.seed, 'va', X.airspeed, 'Bt', X.Bt, ...
        'Bq', X.Bq, 'Bl', X.Bl, 'Mq', X.Mq, 'Ml', X.Ml, 'e0', [E.r.mis.S0.Lc], 'lg', [G.r.mis.S0.L_lin], 'v', X.v); %#ok<AGROW>
end
R = struct('S', S);
% H1 misprediction
pairs = {'P1', 'L', 'Bq', {'light', 'moderate'}; 'P2', 'Q', 'Bl', {'moderate'}; ...
    'P3', 'med', 'Bq', {'light', 'moderate', 'strong'}; 'P4', 'med', 'Bl', {'light', 'moderate', 'strong'}};
p3_material = false;
fprintf('H1 bound misprediction B_ass / B_true (median, HL, p; low / high airspeed half)\n');
for k = 1:size(pairs, 1)
    for c = pairs{k, 4}
        Q = S(strcmp({S.truth}, pairs{k, 2}) & strcmp({S.cls}, c{1}));
        if isempty(Q)
            continue;
        end
        va = [Q.va];
        lo = va < median(va);
        for iW = 1:2
            bt = arrayfun(@(q) q.Bt.Lmed(iW), Q);
            ba = arrayfun(@(q) q.(pairs{k, 3}).Lmed(iW), Q);
            lr = log(ba./bt);
            [p, ~, hl] = wsr(lr);
            m = exp(median(lr));
            mat = (m < 0.91 || m > 1.10) && p < 0.05;
            if strcmp(pairs{k, 1}, 'P3')
                p3_material = p3_material || mat;
            end
            fprintf('  %s %-3s->%s %-8s W %d (n %d): B_true %.0f, B_ass %.0f m | ratio %.2f HL %.2f p %.2g -> %s | low %.2f high %.2f\n', ...
                pairs{k, 1}, pairs{k, 2}, pairs{k, 3}(2), c{1}, Ws(iW), numel(Q), median(bt), median(ba), m, exp(hl), p, ...
                ifs(mat, ifs(m > 1, 'MATERIAL optimistic', 'MATERIAL pessimistic'), 'not material'), ...
                exp(median(lr(lo))), exp(median(lr(~lo))));
        end
    end
end
% H2 / H3 / H4
h2_viol = false;
fprintf('\nH2 / H3 / H4 (median PIT u, sign-test p; gaps)\n');
for tc = {'med', 'light'; 'med', 'moderate'; 'med', 'strong'; 'L', 'light'; 'L', 'moderate'; 'Q', 'moderate'}.'
    Q = S(strcmp({S.truth}, tc{1}) & strcmp({S.cls}, tc{2}));
    if isempty(Q)
        continue;
    end
    for iW = 1:2
        for fn = {'e0', 'lg'}
            Lf = arrayfun(@(q) q.(fn{1})(iW), Q);
            ut = arrayfun(@(q, l) mean(q.v*q.Bt.T(iW, :) < l), Q, Lf);
            uq = arrayfun(@(q, l) mean(q.v*q.Bq.T(iW, :) < l), Q, Lf);
            pt = sign_p(ut);
            pq = sign_p(uq);
            vt = median(ut) > 0.5 && pt < 0.05;
            vq = median(uq) > 0.5 && pq < 0.05;
            h2_viol = h2_viol || vt;
            bt = arrayfun(@(q) q.Bt.Lmed(iW), Q);
            bq = arrayfun(@(q) q.Bq.Lmed(iW), Q);
            fprintf('  T_%-3s %-8s W %d %s (n %d): u(B_true) %.2f p %.2g %s | u(B_Q) %.2f p %.2g %s | /B_true %.2f /B_Q %.2f\n', ...
                tc{1}, tc{2}, Ws(iW), upper(fn{1}), numel(Q), median(ut), pt, ifs(vt, 'VIOLATED', 'ok'), ...
                median(uq), pq, ifs(vq, 'VIOLATED', 'ok'), median(Lf./bt), median(Lf./bq));
        end
        mq = arrayfun(@(q) q.Mq.Lmed(iW), Q);
        bt = arrayfun(@(q) q.Bt.Lmed(iW), Q);
        fprintf('  T_%-3s %-8s W %d L_mis(Q)/B_true %.2f\n', tc{1}, tc{2}, Ws(iW), median(mq./bt));
    end
end
% H5
Q = S(strcmp({S.truth}, 'L') & strcmp({S.cls}, 'light'));
if ~isempty(Q)
    g = median(arrayfun(@(q) q.lg(1)/q.Bt.Lmed(1), Q));
    fprintf('\nH5 T_L light W 20: median Lg / B_true %.2f -> %s\n', g, ifs(g >= 0.90, 'at the physical limit', 'filter-limited'));
    R.H5 = g;
end
% GS
F = dir(fullfile(root, 'results', 'p2', 'g_med_e0_strong_*.mat'));
Le = []; Lg = []; ninf = 0;
for i = 1:numel(F)
    E = load(fullfile(F(i).folder, F(i).name));
    if E.r.infeasible
        ninf = ninf + 1;
        continue;
    end
    fg = fullfile(F(i).folder, strrep(F(i).name, 'g_med_e0_', 'g_med_lg_'));
    if ~exist(fg, 'file')
        continue;
    end
    G = load(fg);
    Le(end + 1, :) = [E.r.mis.S0.Lc]; %#ok<AGROW>
    Lg(end + 1, :) = [G.r.mis.S0.L_lin]; %#ok<AGROW>
end
fprintf('\nGS strong wind: %d seeds, %d infeasible (%.0f %%), %d feasible pairs\n', numel(F), ninf, 100*ninf/max(numel(F), 1), size(Le, 1));
gs = size(Le, 1) >= 20;
for iW = 1:2
    if size(Le, 1) == 0
        break;
    end
    lr = log(max(Lg(:, iW), fl)./max(Le(:, iW), fl));
    [p, ~, hl, ci] = wsr(lr);
    mr = median(exp(lr));
    ok = mr >= 1.10 && p < 0.05;
    gs = gs && ok;
    fprintf('  W %d: Lg %.0f m, E0 %.0f m | median r %.3f HL %.3f [%.3f, %.3f] p %.3g -> %s\n', Ws(iW), median(Lg(:, iW)), ...
        median(Le(:, iW)), mr, exp(hl), exp(ci(1)), exp(ci(2)), p, ifs(ok, 'PASS', 'FAIL'));
end
fprintf('GS: %s\n', ifs(size(Le, 1) < 20, 'INSUFFICIENT', ifs(gs, 'PASS', 'FAIL')));
R.GS = gs;
R.claim1_robust = ~h2_viol && ~p3_material;
fprintf('\nClaim 1: H2 violation %d, P3 material %d -> %s\n', h2_viol, p3_material, ...
    ifs(R.claim1_robust, 'robust to the drag law', 'carries the measured misprediction'));
save(fullfile(root, 'results', 'b1h_summary.mat'), 'R', '-v7');
end

function s = ifs(b, a, c)
if b
    s = a;
else
    s = c;
end
end

function p = sign_p(u)
% two-sided sign test of median(u) = 0.5 (ties at 0.5 dropped)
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

