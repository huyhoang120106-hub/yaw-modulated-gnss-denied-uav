function R = check_e1(set, mode)
%CHECK_E1 Stage E1 (analysis/staged/err/E1_criteria.md).
%   CHECK_E1('dev'): E1-a PRCC, E1-b scope box search, E1-d predictions P1-P3, harm; saves
%   results/e1_scope_dev.mat (box, policy, threshold). CHECK_E1('confirm'): E1-c on the held-out set
%   with the saved box. Both print PASS / FAIL lines with their numbers. CHECK_E1(set, mode) reads
%   results/err/e1_<set>_* with mode 'dev' / 'confirm' (pipeline test on a planted effect).
if nargin < 2
    mode = set;
end
root = add_project_paths();
addpath(fullfile(root, 'experiments', 'p2'));
G = e1_ranges();
Ws = [20 50];
T = load_set(root, set, G);
fprintf('E1 %s: %d conditions with all three policies (%d excluded infeasible / missing)\n', set, ...
    numel(T.c), T.n_drop);
R = struct('set', set, 'n', numel(T.c));
pols = {'sA', 'sB'};
if strcmp(mode, 'dev')
    % --- E1-a PRCC
    [X, names] = factor_matrix(T.c);
    for ip = 1:2
        for iW = 1:2
            y = T.lr.(pols{ip})(:, iW);
            [rho, pv] = prcc(X, y);
            R.prcc.(pols{ip})(iW, :) = rho;
            R.prcc_p.(pols{ip})(iW, :) = pv;
            fprintf('E1-a PRCC %s W %d:', pols{ip}, Ws(iW));
            tb = [names; num2cell(rho); num2cell(pv)];
            fprintf(' %s %+.2f (p %.2g)', tb{:});
            fprintf('\n');
        end
        for iW = 1:2
            m = exp(median(T.lr.(pols{ip})(:, iW)));
            [p, ~, hl, ci] = wsr(T.lr.(pols{ip})(:, iW));
            fprintf('   all dev %s W %d: median r %.2f HL %.2f [%.2f, %.2f] p %.3g | harm r < 0.8: %.2f\n', pols{ip}, ...
                Ws(iW), m, exp(hl), exp(ci(1)), exp(ci(2)), p, mean(T.lr.(pols{ip})(:, iW) < log(0.8)));
        end
    end
    % --- E1-b scope
    C = clauses(T.c);
    best = struct('pol', '', 'thr', NaN, 'box', [], 'n', 0, 'm', -Inf);
    for thr = [1.5 1.2]
        for ip = 1:2
            b = search(T, C, pols{ip}, thr);
            if b.n > best.n || (b.n == best.n && b.n > 0 && b.m > best.m)
                best = b;
                best.pol = pols{ip};
                best.thr = thr;
            end
            fprintf('E1-b %s at %.1f: largest valid box n %d (%s)\n', pols{ip}, thr, b.n, box_str(b.box));
        end
        if best.n > 0
            break;
        end
    end
    if best.n == 0
        fprintf('E1-b: NO SCOPE (no valid box at 1.2)\n');
        R.scope = 'none';
        pol = 'sA';
    else
        lab = 'scope';
        if best.thr < 1.5
            lab = 'weak scope';
        end
        fprintf('E1-b: %s, policy %s: %s, n %d, min-over-W HL lower 95 %% bound %.2f\n', upper(lab), best.pol, ...
            box_str(best.box), best.n, best.m);
        R.scope = lab;
        pol = best.pol;
    end
    R.best = best;
    scope = best;
    save(fullfile(root, 'results', sprintf('e1_scope_%s.mat', set)), 'scope', '-v7');
    % --- E1-d predictions
    k_sig = find(strcmp(names, 'sigma'));
    k_dT = find(strcmp(names, 'dT'));
    ok1 = all(R.prcc.(pol)(:, k_sig) < 0 & R.prcc_p.(pol)(:, k_sig) < 0.05) && ...
        all(R.prcc.(pol)(:, k_dT) > 0 & R.prcc_p.(pol)(:, k_dT) < 0.05);
    fprintf('E1-d P1 (%s): PRCC sigma %s (p %s), dT %s (p %s) -> %s\n', pol, mat2str(R.prcc.(pol)(:, k_sig).', 2), ...
        mat2str(R.prcc_p.(pol)(:, k_sig).', 2), mat2str(R.prcc.(pol)(:, k_dT).', 2), ...
        mat2str(R.prcc_p.(pol)(:, k_dT).', 2), pf(ok1));
    sg = [T.c.sigma].';
    ok2 = true;
    for iW = 1:2
        d = T.lr.sB(sg >= 0.3, iW) - T.lr.sA(sg >= 0.3, iW);
        [p, ~, hl] = wsr(d);
        ok2 = ok2 && median(d) > 0 && p < 0.05;
        fprintf('E1-d P2 W %d (n %d): median L*_sB / L*_sA %.2f HL %.2f p %.3g\n', Ws(iW), numel(d), exp(median(d)), ...
            exp(hl), p);
    end
    fprintf('E1-d P2: %s\n', pf(ok2));
    vk = strcmp({T.c.model}, 'vonkarman').';
    ok3 = true;
    for iW = 1:2
        a = T.lr.(pol)(sg >= 0.2 & vk, iW);
        b = T.lr.(pol)(sg >= 0.2 & ~vk, iW);
        p = ranksum_p(a, b);
        ok3 = ok3 && median(a) < median(b) && p < 0.05;
        fprintf('E1-d P3 W %d: median r vK %.2f (n %d) Dryden %.2f (n %d) Mann-Whitney p %.3g\n', Ws(iW), ...
            exp(median(a)), numel(a), exp(median(b)), numel(b), p);
    end
    fprintf('E1-d P3: %s\n', pf(ok3));
    R.P = [ok1 ok2 ok3];
else
    S = load(fullfile(root, 'results', sprintf('e1_scope_%s.mat', strrep(set, 'confirm', 'dev'))));
    sc = S.scope;
    if sc.n == 0
        error('check_e1:noscope', 'E1-b found no scope: nothing to confirm');
    end
    in = arrayfun(@(c) e1_in_box(c, sc.box), T.c).';
    fprintf('box %s, policy %s, threshold %.1f: %d inside, %d outside\n', box_str(sc.box), sc.pol, sc.thr, sum(in), ...
        sum(~in));
    conf = true;
    weaker = true;
    for iW = 1:2
        y = T.lr.(sc.pol)(in, iW);
        [p, ~, hl, ci] = wsr(y);
        conf = conf && exp(hl) >= sc.thr && p < 0.05;
        weaker = weaker && exp(hl) >= 1.1 && p < 0.05;
        yo = T.lr.(sc.pol)(~in, iW);
        [po, ~, hlo] = wsr(yo);
        fprintf('E1-c W %d inside (n %d): HL r %.2f [%.2f, %.2f] median %.2f p %.3g | outside (n %d): HL %.2f p %.3g\n', ...
            Ws(iW), numel(y), exp(hl), exp(ci(1)), exp(ci(2)), exp(median(y)), p, numel(yo), exp(hlo), po);
    end
    if conf
        R.verdict = 'CONFIRMED';
    elseif weaker
        R.verdict = 'CONFIRMED WEAKER';
    else
        R.verdict = 'NOT CONFIRMED';
    end
    fprintf('E1-c: %s\n', R.verdict);
end
R.T = T;
save(fullfile(root, 'results', sprintf('e1_%s_summary.mat', set)), 'R', '-v7');
end

function T = load_set(root, set, G)
F = dir(fullfile(root, 'results', 'err', sprintf('e1_%s_fixed_*.mat', set)));
T = struct('c', [], 'n_drop', 0);
T.lr = struct('sA', zeros(0, 2), 'sB', zeros(0, 2));
T.L = struct('fixed', zeros(0, 2), 'sA', zeros(0, 2), 'sB', zeros(0, 2));
cs = {};
for i = 1:numel(F)
    A = load(fullfile(F(i).folder, F(i).name));
    ok = ~A.r.infeasible;
    B = struct();
    for q = {'sA', 'sB'}
        f = fullfile(F(i).folder, strrep(F(i).name, '_fixed_', ['_' q{1} '_']));
        ok = ok && exist(f, 'file');
        if ok
            Z = load(f);
            B.(q{1}) = Z.r;
            ok = ok && ~Z.r.infeasible;
        end
    end
    if ~ok
        T.n_drop = T.n_drop + 1;
        continue;
    end
    a = [A.r.mis.S0.Lc];
    T.L.fixed(end + 1, :) = a;
    for q = {'sA', 'sB'}
        b = [B.(q{1}).mis.S0.Lc];
        T.L.(q{1})(end + 1, :) = b;
        T.lr.(q{1})(end + 1, :) = log(max(b, G.floor_L)./max(a, G.floor_L));
    end
    cs{end + 1} = A.r.cond; %#ok<AGROW>
end
T.c = [cs{:}];
end

function [X, names] = factor_matrix(c)
names = {'speed', 'sigma', 'dT', 'abs_u', 'share', 'L_scale', 'vK', 'cal', 'ramp', 'gust'};
X = [[c.speed].', [c.sigma].', [c.dT].', abs([c.drag_u]).', [c.share].', [c.L_scale].', ...
    strcmp({c.model}, 'vonkarman').', [c.cal].', strcmp({c.form}, 'ramp').', strcmp({c.form}, 'gust').'];
end

function [rho, pv] = prcc(X, y)
% partial rank correlation of y with each column of X, the other columns' ranks partialled out
n = numel(y);
k = size(X, 2);
Rx = zeros(size(X));
for j = 1:k
    Rx(:, j) = mid_rank(X(:, j));
end
ry = mid_rank(y);
rho = zeros(1, k);
pv = zeros(1, k);
for j = 1:k
    Z = [ones(n, 1), Rx(:, [1:j - 1, j + 1:k])];
    ex = Rx(:, j) - Z*(Z\Rx(:, j));
    ey = ry - Z*(Z\ry);
    rho(j) = (ex.'*ey)/sqrt((ex.'*ex)*(ey.'*ey));
    df = n - 2 - (k - 1);
    t = rho(j)*sqrt(df/max(1 - rho(j)^2, eps));
    pv(j) = 2*(1 - tcdf_local(abs(t), df));
end
end

function r = mid_rank(x)
x = x(:);
[s, o] = sort(x);
r = zeros(size(x));
r(o) = 1:numel(x);
i = 1;
while i <= numel(s)
    j = i;
    while j < numel(s) && s(j + 1) == s(i)
        j = j + 1;
    end
    r(o(i:j)) = (i + j)/2;
    i = j + 1;
end
end

function F = tcdf_local(t, df)
% Student t CDF from the regularised incomplete beta (base MATLAB / Octave betainc)
F = 1 - 0.5*betainc(df/(df + t^2), df/2, 0.5);
end

function p = ranksum_p(a, b)
% two-sided Mann-Whitney U, normal approximation with tie correction
a = a(:);
b = b(:);
na = numel(a);
nb = numel(b);
if na == 0 || nb == 0
    p = NaN;
    return;
end
r = mid_rank([a; b]);
U = sum(r(1:na)) - na*(na + 1)/2;
N = na + nb;
[~, ~, j] = unique([a; b]);
t = accumarray(j(:), 1);
sg = sqrt(na*nb/12*((N + 1) - sum(t.^3 - t)/(N*(N - 1))));
p = erfc(abs(U - na*nb/2)/sg/sqrt(2));
end

function C = clauses(c)
C = struct('field', {}, 'op', {}, 'val', {});
cont = {'speed', '<='; 'speed', '>='; 'sigma', '<='; 'dT', '>='; 'abs_drag_u', '<='; 'share', '<='; ...
    'share', '>='; 'L_scale', '<='; 'L_scale', '>='};
for i = 1:size(cont, 1)
    if strcmp(cont{i, 1}, 'abs_drag_u')
        x = abs([c.drag_u]);
    else
        x = [c.(cont{i, 1})];
    end
    x = sort(x);
    for q = 0.1:0.1:0.9
        v = x(max(1, round(q*numel(x))));
        C(end + 1) = struct('field', cont{i, 1}, 'op', cont{i, 2}, 'val', v); %#ok<AGROW>
    end
end
C(end + 1) = struct('field', 'model', 'op', '==', 'val', 'dryden');
C(end + 1) = struct('field', 'model', 'op', '==', 'val', 'vonkarman');
C(end + 1) = struct('field', 'cal', 'op', '==', 'val', true);
C(end + 1) = struct('field', 'cal', 'op', '==', 'val', false);
for f = {'steady', 'ramp', 'gust'}
    C(end + 1) = struct('field', 'form', 'op', '==', 'val', f{1}); %#ok<AGROW>
end
end

function b = search(T, C, pol, thr)
nc = numel(C);
M = false(numel(T.c), nc);
for j = 1:nc
    M(:, j) = arrayfun(@(x) e1_in_box(x, C(j)), T.c).';
end
b = struct('box', [], 'n', 0, 'm', -Inf);
for i = 1:nc
    for j = i:nc
        in = M(:, i) & M(:, j);
        n = sum(in);
        if n < 25 || n < b.n
            continue;
        end
        m = Inf;
        ok = true;
        for iW = 1:2
            y = T.lr.(pol)(in, iW);
            [~, ~, ~, ci] = wsr(y);
            lo = exp(ci(1));
            ok = ok && lo >= thr;
            m = min(m, lo);
        end
        if ok && (n > b.n || m > b.m)
            if i == j
                bx = C(i);
            else
                bx = [C(i), C(j)];
            end
            b = struct('box', bx, 'n', n, 'm', m);
        end
    end
end
end

function s = box_str(box)
s = '';
for j = 1:numel(box)
    v = box(j).val;
    if ischar(v)
        vs = v;
    elseif islogical(v)
        vs = mat2str(v);
    else
        vs = sprintf('%.3g', v);
    end
    s = [s, sprintf('%s %s %s', box(j).field, box(j).op, vs)]; %#ok<AGROW>
    if j < numel(box)
        s = [s, ' & ']; %#ok<AGROW>
    end
end
if isempty(s)
    s = '-';
end
end

function s = pf(ok)
if ok
    s = 'PASS';
else
    s = 'FAIL';
end
end

function [p, n, hl, ci] = wsr(d)
% Wilcoxon signed-rank test (two-sided), zeros dropped; Hodges-Lehmann estimate and 95 % CI from
% the Walsh averages. Exact null if the |d| have no ties, else normal with tie correction (as R0).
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
for j = 1:numel(u)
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
    p = max(0, min(1, 2*min(pl, pu)));
    kc = find(cdf > 0.025, 1) - 1;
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
