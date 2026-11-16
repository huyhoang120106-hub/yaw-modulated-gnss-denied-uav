function S = g3f_summary(od, set, seeds)
%G3F_SUMMARY Stage G3f (analysis/staged/env/G3f_criteria.md): E1h against the nine competitor flyers under the
%   real coloured vibration. Optional set (default 'g3f') and seeds (default G3F_CELLS seeds).
%   A flight whose true ground speed (median over the first 30 s after the loss) is more than 50 % off the
%   commanded speed does not fly the mission (a speed fault, seen in the pilot): it counts as a loss of control
%   at the loss (L* = 0, L^ = 0), as G3d's loss of control before the loss.
%   A. Safe distance L*_W (W = 20, 50 m) as G3d: per core cell and W the best competitor is the one of the nine
%      with the largest median L*; the paired Hodges-Lehmann ratio L*(E1h) / L*(best) with a 95 % CI.
%      DECISION G3f: PASS if in every decision cell (mid and high vibration) the CI is above 1 at both W, in the
%      low-vibration cells E1h is not below the best (CI upper bound >= 1) at both W, and no file is missing.
%   B. Guaranteed safe distance L^_W (the honest 95 % prediction, as G4b): every method calibrated the same way:
%      its own position covariance (env.Pp), a scale kappa per group of the vehicle's measured vibration (env.dn0,
%      sensor statistic) and per W, the smallest kappa with <= 5 % misses, fitted by 2-fold cross-fitting over the
%      seed parity (fitted on one half, applied to the other). Per method: the miss rate; per core cell and W: the
%      best competitor by median L^ and the paired HL ratio L^(E1h) / L^(best). DECISION G3f-guaranteed (second
%      decision): PASS if in every decision cell the CI is above 1 at both W.
if nargin < 1 || isempty(od)
    od = fullfile('results', 'env');
end
if nargin < 2 || isempty(set)
    set = 'g3f';
end
root = add_project_paths();
addpath(fullfile(root, 'checks'));
[conds, s0, ~, cells, mains, core, hv] = g3f_cells();
if nargin < 3 || isempty(seeds)
    seeds = s0;
end
H = conds(1).horizon;
Wv = [20 50];                       % [m] CHECK: stage P2 corridor widths (as G3d)
epsm = Wv/2;                        % [m] CHECK: violation = position error > W / 2 (P2)
Lfloor = 1;                         % [m] CHECK: L* floor for the log ratio (as G3d)
sp_tol = 0.5;                       % [-] CHECK: speed fault: the true ground speed (median over the first sp_T s after
sp_T = 30;                          % [s] CHECK:   the loss) off the commanded speed by more than 50 % (G3f_criteria.md)
c95 = 5.991;                        % [-] SOURCE: chi-square, 2 dof, 95 % quantile
miss_max = 0.05;                    % [-] CHECK: G4 (honest at 95 %)
g_bounds = [0.6 1.3];               % [m/s^2] CHECK: measured-vibration groups (as G4b)
kgrid = logspace(-2, 3, 401);       % NUMERIC: covariance scale grid (as G4b)
names = {'E0', 'A2', 'Crocoll', 'IAE-R', 'IAE-R(s)', 'IAE-Q', 'IAE-Q(s)', 'VB', 'VB(s)', 'E1h'};
ncmp = 9;
ie = 10;
nc = numel(cells);
ns = numel(seeds);
nm = numel(mains);
D = NaN(nc, ns, nm, 2);
T = NaN(nc, ns, nm, 2);
DV = zeros(nc, ns, nm, 2);
Mi = zeros(nc, nm);
In = zeros(nc, nm);
SF = zeros(nc, nm);                 % speed faults per cell and method
FL = cell(nc, ns, nm);              % per flight: t, d, lam (P_pos largest eigenvalue), true L*, censoring, group
tags = cell(1, nc);
for ic = 1:nc
    c = cells(ic);
    tags{ic} = sprintf('%s_v%d_%s', c.wind, round(c.speed), c.model);
    for im = 1:nm
        for is = 1:ns
            f = fullfile(od, sprintf('%s_%s_v%d_%s_Y0_cl%s_%d.mat', set, c.wind, round(c.speed), c.model, ...
                mains(im).name, seeds(is)));
            if ~exist(f, 'file')
                Mi(ic, im) = Mi(ic, im) + 1;
                continue;
            end
            Z = load(f);
            if ~isfield(Z.r, 'mis')
                In(ic, im) = In(ic, im) + 1;
                continue;
            end
            S0 = Z.r.mis.S0(1);
            e = S0.env;
            td = S0.diverged - Z.r.t_loss;
            if ~isempty(e.t) && ~(isfinite(td) && td < 0)
                ks = e.t <= sp_T;
                vg = median(diff([0, e.d(ks)])./diff([0, e.t(ks)]));
                if abs(vg/c.speed - 1) > sp_tol
                    td = -1;                % speed fault: the mission is not flown; counted as a loss of control
                    SF(ic, im) = SF(ic, im) + 1;   % at the loss (L* = 0, L^ = 0)
                end
            end
            if isfinite(td)
                DV(ic, is, im, 1 + (td >= 0)) = 1;
            end
            j = find(strcmp(Z.r.bank, mains(im).name), 1);
            if isempty(e.t)
                v = zeros(1, 0);
            else
                v = e.e(j + 1, :);
            end
            [T(ic, is, im, :), D(ic, is, im, :)] = t_eps(e.t, e.d, v, epsm, H, td);
            if ~isempty(e.t) && isfield(e, 'dn0') && ~isempty(e.dn0)
                Pp = e.Pp(3*j + (1:3), :);
                lam = (Pp(1, :) + Pp(3, :))/2 + sqrt(((Pp(1, :) - Pp(3, :))/2).^2 + Pp(2, :).^2);
                sm = sqrt(mean(e.dn0));
                FL{ic, is, im} = struct('t', e.t, 'd', e.d, 'lam', lam, 'Lt', squeeze(D(ic, is, im, :)).', ...
                    'cen', squeeze(T(ic, is, im, :)).' >= H, 'g', 1 + (sm >= g_bounds(1)) + (sm >= g_bounds(2)), ...
                    'dmax', e.d(end), 'odd', mod(seeds(is), 2) == 1, 'pre', isfinite(td) && td < 0);
            end
        end
    end
end
miss = sum(Mi(:));
fprintf('G3f [%s]: E1h against the competitors (each as its source), real coloured vibration, seeds %d-%d, %d s branch\n', ...
    set, seeds(1), seeds(end), H);
fprintf('missing files: %d; infeasible flights: %d\n', miss, sum(In(:)));
for m = 1:nm
    fprintf('  %-9s lost control before / after the loss: %d / %d (of which speed faults: %d)\n', names{m}, ...
        sum(sum(DV(:, :, m, 1))), sum(sum(DV(:, :, m, 2))), sum(SF(:, m)));
end
% ---------------- A. safe distance ----------------
fprintf('\nA. SAFE DISTANCE L*\n');
pass = false(nc, 2);
notbelow = false(nc, 2);
for ic = 1:nc
    fprintf('%s%s\n', tags{ic}, ifelse(any(hv == ic), '  (decision cell)', '  (low vibration: not below)'));
    for q = 1:2
        Dq = squeeze(D(ic, :, :, q));
        Tq = squeeze(T(ic, :, :, q));
        md = arrayfun(@(m) nmedian(Dq(:, m)), 1:nm);
        [~, ib] = max(md(1:ncmp));
        nmd = [names; num2cell(md)];
        fprintf('  W %2d m: median L* [m]', Wv(q));
        fprintf(' %s %.0f,', nmd{:});
        fprintf(' best competitor %s\n', names{ib});
        R = hlr(Dq(:, ie), Dq(:, ib), Tq(:, ie), Tq(:, ib), H, Lfloor);
        pass(ic, q) = R.lo > 1;
        notbelow(ic, q) = R.hi >= 1;
        fprintf('    E1h / best (%s) HL %.2f [%.2f, %.2f] (%d)\n', names{ib}, R.hl, R.lo, R.hi, R.n);
        for m = 1:ncmp
            if m ~= ib
                R = hlr(Dq(:, ie), Dq(:, m), Tq(:, ie), Tq(:, m), H, Lfloor);
                fprintf('    E1h / %-9s HL %.2f [%.2f, %.2f] (%d)\n', names{m}, R.hl, R.lo, R.hi, R.n);
            end
        end
    end
end
lo = setdiff(core, hv);
okA = all(all(pass(hv, :))) && all(all(notbelow(lo, :))) && miss == 0;
fprintf('\ndecision cells passing at W 20 / 50: %d / %d of %d; low cells not below at both W: %d of %d; missing %d\n', ...
    sum(pass(hv, 1)), sum(pass(hv, 2)), numel(hv), sum(all(notbelow(lo, :), 2)), numel(lo), miss);
fprintf('DECISION G3f: %s\n', ifelse(okA, 'PASS', 'FAIL'));
% ---------------- B. guaranteed safe distance ----------------
fprintf('\nB. GUARANTEED SAFE DISTANCE L^ (honest at 95 %%, every method calibrated the same way, 2-fold cross-fitted)\n');
LH = NaN(nc, ns, nm, 2);
MS = NaN(nc, ns, nm, 2);
for m = 1:nm
    for half = [true false]
        fitk = kfit(FL(:, :, m), ~half, kgrid, c95, Wv, miss_max, g_bounds);   % fitted on the other half
        for ic = 1:nc
            for is = 1:ns
                f = FL{ic, is, m};
                if isempty(f) || f.odd ~= half
                    continue;
                end
                for q = 1:2
                    [LH(ic, is, m, q), MS(ic, is, m, q)] = lhat(f, fitk(f.g, q), c95, Wv(q));
                end
            end
        end
    end
    mr = squeeze(MS(:, :, m, :));
    fprintf('  %-9s miss rate (validation halves) W 20 / 50: %.3f / %.3f\n', names{m}, nmean(mr(:, :, 1)), nmean(mr(:, :, 2)));
end
passB = false(nc, 2);
for ic = 1:nc
    fprintf('%s%s\n', tags{ic}, ifelse(any(hv == ic), '  (decision cell)', ''));
    for q = 1:2
        Lq = squeeze(LH(ic, :, :, q));
        md = arrayfun(@(m) nmedian(Lq(:, m)), 1:nm);
        [~, ib] = max(md(1:ncmp));
        nmd = [names; num2cell(md)];
        fprintf('  W %2d m: median L^ [m]', Wv(q));
        fprintf(' %s %.0f,', nmd{:});
        fprintf(' best competitor %s\n', names{ib});
        R = hlr(Lq(:, ie), Lq(:, ib), zeros(ns, 1), zeros(ns, 1), H, Lfloor);
        passB(ic, q) = R.lo > 1;
        fprintf('    E1h / best (%s) HL %.2f [%.2f, %.2f] (%d)\n', names{ib}, R.hl, R.lo, R.hi, R.n);
    end
end
okB = all(all(passB(hv, :))) && miss == 0;
fprintf('\ndecision cells with E1h''s guaranteed distance above the best at W 20 / 50: %d / %d of %d\n', ...
    sum(passB(hv, 1)), sum(passB(hv, 2)), numel(hv));
fprintf('DECISION G3f-guaranteed: %s\n', ifelse(okB, 'PASS', 'FAIL'));
S = struct('tags', {tags}, 'names', {names}, 'D', D, 'T', T, 'LH', LH, 'MS', MS, 'DV', DV, 'pass', pass, ...
    'passB', passB, 'decision', ifelse(okA, 'PASS', 'FAIL'), 'decision_guaranteed', ifelse(okB, 'PASS', 'FAIL'));
end

function K = kfit(F, use_odd, kgrid, c95, Wv, miss_max, gb)
% kappa per measured-vibration group and W: the smallest kappa on kgrid with <= miss_max misses over the
% method's flights of the given seed parity (all cells pooled); a group with fewer than 10 usable flights
% (not censored, no loss of control) takes the pooled fit. Fast: per flight the smallest scale that avoids its miss, k_i = (W/2)^2 / (c95 max lambda up to its L*), gives
% the start (the (1 - miss_max) quantile); the miss rate is then checked with LHAT, stepping up the grid.
ng = numel(gb) + 1;
K = NaN(ng, 2);
K0 = kgrid(end)*[1 1];
fl = {};
for i = 1:numel(F)
    if ~isempty(F{i}) && F{i}.odd == use_odd
        fl{end + 1} = F{i}; %#ok<AGROW>
    end
end
for gi = 0:ng
    if gi == 0
        sel = fl;
    else
        sel = fl(cellfun(@(x) x.g == gi, fl));
    end
    if isempty(sel)
        continue;
    end
    for q = 1:2
        ki = zeros(1, numel(sel));
        for i = 1:numel(sel)
            x = sel{i};
            if x.pre || x.cen(q)
                continue;           % never a miss
            end
            kk = find([0, x.d] <= x.Lt(q));
            lamt = [0, x.lam];
            ki(i) = (Wv(q)/2)^2/(c95*max(max(lamt(kk)), eps));
        end
        if gi > 0 && sum(ki > 0) < 10   % CHECK: a group with fewer than 10 usable fit flights takes the pooled kappa
            continue;
        end
        if gi == 0 && ~any(ki > 0)
            continue;               % no usable flight at all: the most cautious kappa (the grid's end) stays
        end
        ks = sort(ki);
        k0 = ks(max(1, ceil((1 - miss_max)*numel(ks))));
        j = find(kgrid >= k0, 1);
        if isempty(j)
            j = numel(kgrid);
        end
        while j < numel(kgrid)
            ms = zeros(1, numel(sel));
            for i = 1:numel(sel)
                [~, ms(i)] = lhat(sel{i}, kgrid(j), c95, Wv(q));
            end
            if mean(ms) <= miss_max
                break;
            end
            j = j + 1;
        end
        if gi == 0
            K0(q) = kgrid(j);
        else
            K(gi, q) = kgrid(j);
        end
    end
end
for gi = 1:ng
    for q = 1:2
        if isnan(K(gi, q))
            K(gi, q) = K0(q);
        end
    end
end
end

function [L, ms] = lhat(f, k, c95, W)
% Guaranteed distance at scale k (the distance at the first crossing of W/2 by the 95 % radius, capped at the
% branch) and whether it misses (L^ > true L*, the truth not censored). A loss of control before the loss: L^ 0.
if f.pre
    L = 0;
    ms = 0;
    return;
end
q = 1 + (W > 20);
rad = sqrt(k*c95*f.lam);
t = [0, f.t];
d = [0, f.d];
r = [0, rad];
j = find(r > W/2, 1);
if isempty(j)
    L = f.dmax;
else
    a = (W/2 - r(j - 1))/(r(j) - r(j - 1));
    L = d(j - 1) + a*(d(j) - d(j - 1));
end
ms = ~f.cen(q) && L > f.Lt(q);
end

function m = nmean(x)
x = x(isfinite(x));
m = NaN;
if ~isempty(x)
    m = mean(x);
end
end

function R = hlr(a, b, ta, tb, H, Lf)
% Paired HL ratio a / b with 95 % CI (WSR_HL on log ratios); pairs censored at H in both left out; L* = 0
% (lost before the loss) floored at 1 m (G3c).
a(a < Lf) = Lf;                     % NaN (missing / infeasible) stays NaN: MAX would turn it into Lf
b(b < Lf) = Lf;
k = ~isnan(a) & ~isnan(b) & ~(ta >= H & tb >= H);
lr = log(a(k)./b(k));
R = struct('hl', NaN, 'lo', NaN, 'hi', NaN, 'n', sum(k));
if R.n >= 5 && any(lr ~= 0)
    [~, ~, hl, ci] = wsr_hl(lr(:).');
    R.hl = exp(hl);
    R.lo = exp(ci(1));
    R.hi = exp(ci(2));
elseif R.n >= 5
    R.hl = 1;
    R.lo = 1;
    R.hi = 1;
end
end

function [T, D] = t_eps(t, d, e, epsm, H, td)
% As ENV1D_SUMMARY / ENVG_SUMMARY: first crossing of eps (linear interpolation), censored at H; a
% divergence ends the branch at td.
t = [0, t];
d = [0, d];
e = [0, e];
T = NaN(1, numel(epsm));
D = NaN(1, numel(epsm));
for q = 1:numel(epsm)
    j = find(e > epsm(q), 1);
    if isempty(j) && isfinite(td)
        T(q) = max(td, 0);
        D(q) = d(find(isfinite(d) & t <= max(td, 0), 1, 'last'));
    elseif isempty(j)
        T(q) = H;
        D(q) = d(find(isfinite(d), 1, 'last'));
    else
        a = (epsm(q) - e(j - 1))/(e(j) - e(j - 1));
        T(q) = t(j - 1) + a*(t(j) - t(j - 1));
        D(q) = d(j - 1) + a*(d(j) - d(j - 1));
    end
end
end

function m = nmedian(x)
x = x(~isnan(x));
m = NaN;
if ~isempty(x)
    m = median(x);
end
end

function s = ifelse(c, a, b)
if c
    s = a;
else
    s = b;
end
end
