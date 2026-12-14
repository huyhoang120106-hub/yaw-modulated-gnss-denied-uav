function S = envh_summary(od, v0_ext, set, seeds)
%ENVH_SUMMARY Stage ENV-H diagnosis (analysis/staged/env/ENVH_criteria.md): where the position error of
%   the flying estimator (E0, kdall; closed loop) comes from after the loss.
%   At time t after the loss, with e = position error, ep0 = e at the loss, ew0 = wind error at the loss:
%     (1) air  A  = int (air-velocity error)           the drag / airspeed model
%     (2a) wl Wa = ew0 * t                              wind error already present at the loss
%     (2b) wc Wb = int (wind error) - Wa                wind change after the loss not followed
%     (3) cor R  = e - ep0 - A - int (wind error)       position corrections of the filter, discretisation
%     (0) ep0
%   Norm share s_X = |X| / sum of the five norms; cancellation kappa = |e| / sum of the norms; wind
%   tracking rho = 1 - |Wb| / |int (true wind change)|.
%   v0_ext (revision 1): the result of experiments/p2/envh_v0.py (true = PASS), used when the ENV-G
%   flight files are not available for the file-by-file comparison.
%   set, seeds (optional, stage ENV-H2): file set name (default 'envh') and seeds (default ENVH_CELLS).
if nargin < 1 || isempty(od)
    od = fullfile('results', 'env');
end
[conds, seeds0, e_stop, tq] = envh_cells();
if nargin < 3 || isempty(set)
    set = 'envh';
end
if nargin < 4 || isempty(seeds)
    seeds = seeds0;
end
eps50 = 50;                          % [m] CHECK: deviation for the primary time T50 (as ENV-G)
tol_v0 = 1e-6;                       % [m] CHECK: V0 reproduction tolerance (same flights as ENV-G)
v1_max = 0.20;                       % [-] CHECK: V1 largest median share of the corrections (3)
root_min = 0.50;                     % [-] CHECK: a component is the root if its median share >= this
turb = {'dry05', 'dry10', 'vk05', 'light', 'moderate'};   % decision cells (the wind changes)
winds = unique({conds.wind}, 'stable');
mains = {'std', 'kdall'};
names = {'air (1)', 'wind at loss (2a)', 'wind change (2b)', 'corrections (3)', 'initial (0)'};
nt = numel(tq) + 1;                  % times: T50, then tq
SH = NaN(numel(winds), numel(seeds), 2, nt, 5);
KA = NaN(numel(winds), numel(seeds), 2, nt);
RH = NaN(numel(winds), numel(seeds), 2, nt);
TT = NaN(numel(winds), numel(seeds), 2);
DVb = false(numel(winds), numel(seeds));
v0 = 0;
nv0 = 0;
nmiss = 0;
for ic = 1:numel(winds)
    c = conds(find(strcmp({conds.wind}, winds{ic}), 1));
    tag = sprintf('%s_v%d_%s_%s', c.wind, round(c.speed), c.model, c.yaw);
    for is = 1:numel(seeds)
        for im = 1:2
            f = fullfile(od, sprintf('%s_%s_cl%s_%d.mat', set, tag, mains{im}, seeds(is)));
            if ~exist(f, 'file')
                nmiss = nmiss + 1;
                continue;
            end
            Z = load(f);
            S0 = Z.r.mis.S0(1);
            td = S0.diverged - Z.r.t_loss;
            if isfinite(td) && td < 0
                DVb(ic, is) = true;
            end
            g = fullfile(od, sprintf('envg_%s_cl%s_%d.mat', tag, mains{im}, seeds(is)));
            if exist(g, 'file')
                G = load(g);
                nv0 = nv0 + 1;
                a = S0.env.e(1, :);
                b = G.r.mis.S0(1).env.e(1, :);
                if numel(a) ~= numel(b)
                    v0 = Inf;
                else
                    d = abs(a - b);
                    d(isnan(a) & isnan(b)) = 0;
                    v0 = max([v0, d]);
                end
            end
            en = S0.env;
            if isempty(en.t)
                continue;
            end
            e = en.sw(9:10, :);
            ne = sqrt(sum(e.^2, 1));
            i50 = find(ne >= eps50, 1);
            if ~isempty(i50)
                TT(ic, is, im) = en.t(i50);
            end
            idx = NaN(1, nt);
            if ~isempty(i50)
                idx(1) = i50;
            end
            for q = 1:numel(tq)
                i = find(abs(en.t - tq(q)) < 1e-6, 1);
                if ~isempty(i)
                    idx(q + 1) = i;
                end
            end
            for q = 1:nt
                i = idx(q);
                if isnan(i) || ~all(isfinite(e(:, i)))
                    continue;
                end
                t = en.t(i);
                A = en.sw(1:2, i);
                Wa = en.ew0*t;
                Wb = en.sw(3:4, i) - Wa;
                R = e(:, i) - en.ep0 - A - en.sw(3:4, i);
                X = [A, Wa, Wb, R, en.ep0];
                nx = sqrt(sum(X.^2, 1));
                SH(ic, is, im, q, :) = nx/sum(nx);
                KA(ic, is, im, q) = norm(e(:, i))/sum(nx);
                RH(ic, is, im, q) = 1 - norm(Wb)/max(norm(en.sw(5:6, i)), eps);
            end
        end
    end
end
% flights of a (cell, seed) pair with a divergence before the loss are left out
for im = 1:2
    for q = 1:nt
        for k = 1:5
            x = SH(:, :, im, q, k);
            x(DVb) = NaN;
            SH(:, :, im, q, k) = x;
        end
        x = KA(:, :, im, q);
        x(DVb) = NaN;
        KA(:, :, im, q) = x;
        x = RH(:, :, im, q);
        x(DVb) = NaN;
        RH(:, :, im, q) = x;
    end
end
it = ismember(winds, turb);
tl = [{'T50'}, arrayfun(@(x) sprintf('%d s', x), tq, 'UniformOutput', false)];
fprintf('ENV-H diagnosis, set %s (Octave, dev seeds %d-%d, closed loop, E0 and kdall flying)\n', ...
    set, seeds(1), seeds(end));
fprintf('missing files %d; (cell, seed) pairs left out (divergence before the loss) %d\n', nmiss, sum(DVb(:)));
if nv0 > 0
    ok0 = v0 <= tol_v0;
    fprintf('V0 reproduction of ENV-G (%d files): max |e difference| %.3g m (<= %g): %s\n', nv0, v0, tol_v0, pf(ok0));
else
    ok0 = nargin >= 2 && isequal(v0_ext, true);
    fprintf('V0 (revision 1, envh_v0.py on the per-cell medians): %s\n', pf(ok0));
end
lab = {'E0', 'kdall'};
for im = 1:2
    fprintf('\n%s flying: median norm share [95 %% CI] pooled over the turbulent cells (n flights)\n', lab{im});
    for q = 1:nt
        fprintf('  at %-6s', tl{q});
        for k = 1:5
            x = reshape(SH(it, :, im, q, k), [], 1);
            [m, lo, hi, n] = medci(x);
            fprintf(' | %s %.2f [%.2f, %.2f]', names{k}, m, lo, hi);
        end
        [mk, ~, ~, n] = medci(reshape(KA(it, :, im, q), [], 1));
        mr = medci(reshape(RH(it, :, im, q), [], 1));
        fprintf(' | kappa %.2f | wind tracking %.2f | (%d)\n', mk, mr, n);
    end
end
fprintf('\nPer cell, median norm share at T50 (E0 / kdall): air | wind at loss | wind change | corrections | kappa | median T50 [s]\n');
for ic = 1:numel(winds)
    fprintf('  %-9s', winds{ic});
    for k = [1 2 3 4]
        fprintf(' %.2f / %.2f |', medci(reshape(SH(ic, :, 1, 1, k), [], 1)), medci(reshape(SH(ic, :, 2, 1, k), [], 1)));
    end
    fprintf(' %.2f / %.2f | %.0f / %.0f\n', medci(reshape(KA(ic, :, 1, 1), [], 1)), medci(reshape(KA(ic, :, 2, 1), [], 1)), ...
        medn(TT(ic, :, 1)), medn(TT(ic, :, 2)));
end
% decision (kdall flying, at T50, pooled over the turbulent cells)
sh = zeros(1, 5);
for k = 1:5
    sh(k) = medci(reshape(SH(it, :, 2, 1, k), [], 1));
end
ok1 = sh(4) <= v1_max;
if ~ok0 || ~ok1
    verdict = 'INCONCLUSIVE (validity check failed)';
elseif sh(3) >= root_min
    verdict = 'ROOT = wind change after the loss (2b)';
elseif sh(1) >= root_min
    verdict = 'ROOT = air-velocity / drag model (1)';
elseif sh(2) >= root_min
    verdict = 'ROOT = wind error already present at the loss (2a)';
else
    verdict = 'MIXED (no component >= 0.50)';
end
fprintf('\nV1 corrections share (kdall, T50) %.2f (<= %.2f): %s\n', sh(4), v1_max, pf(ok1));
fprintf('DECISION (kdall, T50, turbulent cells): air %.2f, wind at loss %.2f, wind change %.2f -> %s\n', ...
    sh(1), sh(2), sh(3), verdict);
S = struct('SH', SH, 'KA', KA, 'RH', RH, 'TT', TT, 'DVb', DVb, 'v0', v0, 'winds', {winds}, 'tq', tq, ...
    'verdict', verdict, 'share', sh);
end

function [m, lo, hi, n] = medci(x)
% median with a distribution-free 95 % CI (order statistics, normal approximation to the binomial)
x = sort(x(isfinite(x)));
n = numel(x);
if n == 0
    m = NaN; lo = NaN; hi = NaN;
    return;
end
m = median(x);
z = 1.96;                            % [-] CHECK: two-sided 95 %
l = max(1, floor(n/2 - z*sqrt(n)/2));
u = min(n, ceil(n/2 + 1 + z*sqrt(n)/2));
lo = x(l);
hi = x(u);
end

function m = medn(x)
x = x(isfinite(x));
if isempty(x)
    m = NaN;
else
    m = median(x);
end
end

function s = pf(b)
if b
    s = 'PASS';
else
    s = 'FAIL';
end
end
