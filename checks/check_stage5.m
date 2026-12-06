function S = check_stage5()
%CHECK_STAGE5 Staged validation, stage 5 dev (analysis/staged/stage5.md). No claims: dev seeds only.
%   Reads results/stage5_<cfg>_part*.mat (STAGE5_RUN). Escape times per flight and W in {20, 50}
%   m (analysis/criterion_escape.md): T_true (first tau with |p - p_hat| > W/2, censored 121) and
%   T_chi2(k) (first tau with sqrt(5.991 k lambda_max(P)) > W/2, none 120) for E0-std; the same
%   for the shadow FEJ filter (its own estimate and covariance). Methods:
%     M0a  chi2 from E0-std (k = 1)
%     M0b  E0-std P inflated by one scalar k: (cov) the smallest k on the grid with calibration
%          coverage >= 90%; (nees) k = calibration mean position NEES / 2 (tau 1-120 s)
%     M0c  FEJ: (raw) k = 1; (cov) the smallest k with calibration coverage >= 90%. M0c is scored
%          against the FEJ estimate's own T_true.
%     M1   multiplicative split conformal: scores T_true / max(T_chi2, 1) of the calibration
%          flights, q = the floor(alpha (n + 1))-th smallest (alpha 0.10), T = min(120, q T_chi2)
%     M2   M1 plus the scores of the earlier flights of the same cell, in seed order
%   Calibration = the 'main' flights (50 seeds) on the other two MoTUS v1 days (leave one day
%   out), for every cell and every method (k and q are fitted per W).
%   T5.1 every flight finite (estimate, covariance, shadow), no divergence.
%   T5.2 runtime: mean wall time per flight per configuration -> hours for N = 200 per cell on 4
%        workers.
%   T5.3 per cell: coverage P(T_true >= T_M) [Clopper-Pearson 95%] and median T_M / T_true.
%   (C) median T_true with and without the take-off sweeps (same seeds 92101-92120).
%   Writes results/stage5.mat.
root = add_project_paths();
addpath(fullfile(root, 'experiments', 'wpc2'));
cfgs = {'main', 'Dm', 'Dp', 'lower', 'head_q', 'head_3', 'dT1', 'dT4', 'nosweep'};
Wv = [20 50];
alpha = 0.10;
kgrid = exp(linspace(log(0.25), log(1000), 600));
D = struct();
for i = 1:numel(cfgs)
    R = load_set(root, sprintf('stage5_%s_part*.mat', cfgs{i}));
    if ~isempty(R)
        D.(cfgs{i}) = prep(R);
    end
end
assert(isfield(D, 'main') && numel(D.main.seed) == 50, 'stage 5 needs the 50 main flights');
% --- T5.1 / T5.2 --------------------------------------------------------------------------------
nbad = 0;
nall = 0;
fprintf('T5.2 runtime per flight (mean wall [s]) and hours for N = 200 per cell on 4 workers:\n');
for i = 1:numel(cfgs)
    if ~isfield(D, cfgs{i})
        continue;
    end
    d = D.(cfgs{i});
    nbad = nbad + sum(d.bad);
    nall = nall + numel(d.bad);
    fprintf('  %-8s N = %2d: %.0f s/flight -> %.1f h\n', cfgs{i}, numel(d.seed), mean(d.wall), 200*mean(d.wall)/4/3600);
end
S.ok51 = nbad == 0;
fprintf('T5.1 flights with a non-finite log or a divergence: %d of %d: %s\n', nbad, nall, pf(S.ok51));
% --- T5.3 ----------------------------------------------------------------------------------------
cal = D.main;
names = {'M0a', 'M0b_cov', 'M0b_nees', 'M0c_raw', 'M0c_cov', 'M1', 'M2'};
fprintf('\nT5.3 dev (no claim): coverage [CP 95%%] / median T_M/T_true\n');
for i = 1:numel(cfgs)
    if ~isfield(D, cfgs{i}) || strcmp(cfgs{i}, 'nosweep')
        continue;
    end
    d = D.(cfgs{i});
    for Wk = Wv
        iw = find(Wv == Wk);
        N = numel(d.seed);
        T = zeros(numel(names), N);
        Tref = repmat(d.Tt(iw, :), numel(names), 1);
        Tref(4:5, :) = repmat(d.Tts(iw, :), 2, 1);
        [~, ord] = sort(d.seed);
        done = [];
        kb = zeros(1, N);
        kc = kb;
        q1 = kb;
        for jj = ord
            pool = ~strcmp(cal.day, d.day{jj});
            kb(jj) = kcov(cal.r95(:, pool), cal.Tt(iw, pool), Wk, kgrid);
            kn = mean(cal.nees(pool));
            kc(jj) = kcov(cal.r95s(:, pool), cal.Tts(iw, pool), Wk, kgrid);
            rc = cal.Tt(iw, pool)./max(cal.Tc(iw, pool), 1);
            q1(jj) = cquant(rc, alpha);
            q2 = cquant([rc, done], alpha);
            T(1, jj) = d.Tc(iw, jj);
            T(2, jj) = tchi(d.r95(:, jj), Wk, kb(jj));
            T(3, jj) = tchi(d.r95(:, jj), Wk, kn);
            T(4, jj) = d.Tcs(iw, jj);
            T(5, jj) = tchi(d.r95s(:, jj), Wk, kc(jj));
            T(6, jj) = min(120, q1(jj)*d.Tc(iw, jj));
            T(7, jj) = min(120, q2*d.Tc(iw, jj));
            done(end + 1) = d.Tt(iw, jj)/max(d.Tc(iw, jj), 1); %#ok<AGROW>
        end
        row = sprintf('%-8s W %d (N %d, T_true med %.0f s, cens %d):', cfgs{i}, Wk, N, median(d.Tt(iw, :)), sum(d.Tt(iw, :) > 120));
        for m = 1:numel(names)
            k = sum(Tref(m, :) >= T(m, :));
            ci = wpc2_cp(k, N, 0.05);
            ef = median(T(m, :)./Tref(m, :));
            S.(cfgs{i}).(sprintf('W%d', Wk)).(names{m}) = struct('cov', k/N, 'ci', ci, 'eff', ef, 'T', T(m, :));
            row = [row sprintf(' %s %.0f%% [%.0f, %.0f] / %.2f;', names{m}, 100*k/N, 100*ci, ef)]; %#ok<AGROW>
        end
        S.(cfgs{i}).(sprintf('W%d', Wk)).k = struct('M0b_cov', median(kb), 'M0c_cov', median(kc), 'M1_q', median(q1));
        fprintf('%s\n   (median k: M0b %.2f, M0c %.2f; M1 q %.2f)\n', row, median(kb), median(kc), median(q1));
    end
end
fprintf('calibration mean position NEES / 2 (M0b nees k): %.2f\n', mean(cal.nees));
% --- (C) -----------------------------------------------------------------------------------------
if isfield(D, 'nosweep')
    ns = D.nosweep;
    [tf, ia] = ismember(ns.seed, D.main.seed);
    fprintf('\n(C) take-off sweeps, seeds %d-%d (N %d): median T_true with / without sweeps', min(ns.seed), max(ns.seed), sum(tf));
    for Wk = Wv
        iw = find(Wv == Wk);
        a = D.main.Tt(iw, ia(tf));
        b = ns.Tt(iw, tf);
        fprintf('; W %d: %.0f / %.0f s (paired median difference %+.0f s)', Wk, median(a), median(b), median(b - a));
        S.C.(sprintf('W%d', Wk)) = [median(a), median(b)];
    end
    fprintf('\n');
end
save(fullfile(root, 'results', 'stage5.mat'), 'S', '-v7');
end

function d = prep(R)
% Per flight: r95 curves (E0-std, FEJ), T_true / T_chi2 for W = 20, 50, position NEES mean.
[~, o] = sort([R.seed]);
R = R(o);
N = numel(R);
nt = size(R(1).Ppp, 3);
d.seed = [R.seed];
d.day = {R.day};
d.wall = [R.wall];
d.r95 = Inf(nt, N);
d.r95s = Inf(nt, N);
d.e = Inf(nt, N);
d.es = Inf(nt, N);
d.nees = NaN(1, N);
d.bad = false(1, N);
for i = 1:N
    r = R(i);
    d.bad(i) = isfinite(r.diverged) || any(~isfinite([r.x_hat(:); r.Ppp(:); r.x_hat_s(:); r.Ppp_s(:)]));
    ne = zeros(1, nt);
    for j = 1:nt
        e = r.x_true(:, j) - r.x_hat(:, j);
        es = r.x_true(:, j) - r.x_hat_s(:, j);
        P = r.Ppp(:, :, j);
        Ps = r.Ppp_s(:, :, j);
        if all(isfinite([e; P(:)]))
            d.r95(j, i) = sqrt(5.991*max(eig(P)));
            d.e(j, i) = norm(e);
            ne(j) = e.'*(P\e);
        end
        if all(isfinite([es; Ps(:)]))
            d.r95s(j, i) = sqrt(5.991*max(eig(Ps)));
            d.es(j, i) = norm(es);
        end
    end
    d.nees(i) = mean(ne(2:end))/2;
end
Wv = [20 50];
for iw = 1:2
    for i = 1:N
        d.Tt(iw, i) = tfirst(d.e(:, i) > Wv(iw)/2, 121);
        d.Tc(iw, i) = tfirst(d.r95(:, i) > Wv(iw)/2, 120);
        d.Tts(iw, i) = tfirst(d.es(:, i) > Wv(iw)/2, 121);
        d.Tcs(iw, i) = tfirst(d.r95s(:, i) > Wv(iw)/2, 120);
    end
end
end

function t = tfirst(b, none)
j = find(b, 1);
t = none;
if ~isempty(j)
    t = j - 1;
end
end

function T = tchi(r95, W, k)
T = tfirst(sqrt(k)*r95 > W/2, 120);
end

function k = kcov(r95, Tt, W, kgrid)
% Smallest k on the grid with coverage P(T_true >= T_chi2(k)) >= 90% over the pool.
k = kgrid(end);
for kk = kgrid
    Tc = zeros(1, size(r95, 2));
    for i = 1:size(r95, 2)
        Tc(i) = tchi(r95(:, i), W, kk);
    end
    if mean(Tt >= Tc) >= 0.90
        k = kk;
        return;
    end
end
end

function q = cquant(r, alpha)
r = sort(r);
k = floor(alpha*(numel(r) + 1));
q = 0;
if k >= 1
    q = r(k);
end
end

function R = load_set(root, pat)
fs = dir(fullfile(root, 'results', pat));
R = struct([]);
for i = 1:numel(fs)
    L = load(fullfile(root, 'results', fs(i).name));
    if isempty(R)
        R = L.runs;
    else
        R = [R, L.runs]; %#ok<AGROW>
    end
end
end

function s = pf(b)
if b
    s = 'PASS';
else
    s = 'FAIL';
end
end
