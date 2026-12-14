function S = g4b_eval(od, fit, val, kgrid)
%G4B_EVAL Stage G4b (analysis/staged/env/G4b_criteria.md): as G4_EVAL, but the covariance scale is fitted per
%   group of the vehicle's OWN measured vibration (group-conditional, 'Mondrian' conformal calibration; Vovk,
%   Gammerman & Shafer 2005): s_meas = sqrt of the mean over the axes of E1h's accelerometer noise estimate at
%   the loss (env.dn0, the per-sample (a_k - a_k-1)^2 / 2 statistic it uses in flight; no truth), groups by
%   g_bounds (the V1 vibration-group bounds). kappa_hat_{g,W} = per group and W, the smallest kappa on kgrid
%   with the fit set's miss rate in that group <= 5 %. PASS (G4b) as G4 on the validation set, pooled.
%   Earlier G4 help, for the rest:
%   honesty of E1h's own prediction of its safe distance, from flights already flown (no new flight). fit / val: struct(set, cells_fn, seeds) of the fit set and the
%   validation set (defaults: V3's and OHR's E1h flights, real vibration, blocks C and D). Per flight and W
%   (20, 50 m): the true L*_W (first true error > W/2, as G3d) and the predicted L^_W(kappa) = the distance
%   flown when the filter's own 95 % position radius sqrt(kappa c95 lambda_max(P_pos)) first exceeds W/2
%   (1 Hz log env.Pp, linear interpolation; c95 = chi-square 2 dof 95 %); kappa scales the covariance.
%   A miss: L^ > L* (the vehicle believes it is safe when it is not). Censored flights (no true violation
%   in the branch) never count as a miss (L^ is capped at the branch). kappa_hat_W = per corridor width W (the
%   vehicle knows its corridor), the smallest kappa on kgrid with the pooled miss rate on the fit set <= 5 %.
%   PASS (G4) if on the validation set, at kappa_hat_W, the pooled miss rate is <= 5 % and the median L^ / L*
%   >= 0.7, at both W.
if nargin < 1 || isempty(od)
    od = fullfile('results', 'env');
end
if nargin < 2 || isempty(fit)
    fit = struct('set', 'v3', 'cells_fn', @v3_cells, 'seeds', []);
end
if nargin < 3 || isempty(val)
    val = struct('set', 'ohr', 'cells_fn', @ohr_cells, 'seeds', []);
end
if nargin < 4 || isempty(kgrid)
    kgrid = logspace(-2, 3, 401);   % NUMERIC: covariance scale grid, 0.01-1000 (a scale below 1 shrinks a cautious prediction)
end
root = add_project_paths();
addpath(fullfile(root, 'checks'));
Wv = [20 50];                       % [m] CHECK: stage P2 corridor widths (as G3d)
c95 = 5.991;                        % [-] SOURCE: chi-square, 2 dof, 95 % quantile
miss_max = 0.05;                    % [-] CHECK: E1_gates.md G4
ratio_min = 0.7;                    % [-] CHECK: E1_gates.md G4
g_bounds = [0.6 1.3];               % [m/s^2] CHECK: group bounds of the measured per-sample sigma (V1 groups, env_run)
F = collect(od, fit, Wv);
V = collect(od, val, Wv);
fprintf('G4b: honesty of E1h''s predicted safe distance (covariance scale per measured-vibration group and W); fit %s (%d flights), validation %s (%d flights)\n', ...
    fit.set, numel(F.L), val.set, numel(V.L));
F.g = 1 + (F.sm >= g_bounds(1)) + (F.sm >= g_bounds(2));
V.g = 1 + (V.sm >= g_bounds(1)) + (V.sm >= g_bounds(2));
ng = numel(g_bounds) + 1;
fprintf('measured-vibration groups (fit / validation flights): %s / %s\n', mat2str(accumarray(F.g(:), 1, [ng 1]).'), mat2str(accumarray(V.g(:), 1, [ng 1]).'));
K1 = ones(ng, numel(Wv));
[m1, r1] = rates(F, K1, Wv, c95);
fprintf('raw (kappa 1), fit set: miss %.3f / %.3f, median L^/L* %.2f / %.2f (W 20 / 50)\n', m1, r1);
[m1, r1] = rates(V, K1, Wv, c95);
fprintf('raw (kappa 1), validation set: miss %.3f / %.3f, median L^/L* %.2f / %.2f\n', m1, r1);
kh = NaN(ng, numel(Wv));
for gi = 1:ng
    Fg = subset(F, F.g == gi);
    if isempty(Fg.L)
        continue;
    end
    for q = 1:numel(Wv)
        for kk = kgrid
            mf = rates(Fg, kk*ones(ng, numel(Wv)), Wv, c95);
            if mf(q) <= miss_max
                kh(gi, q) = kk;
                break;
            end
        end
    end
end
for gi = 1:ng
    fprintf('group %d: kappa_hat W 20 / 50 = %.2f / %.2f (sigma x %.2f / %.2f)\n', gi, kh(gi, :), sqrt(kh(gi, :)));
end
if any(isnan(kh(:)))
    fprintf('a group has no fit flights or no kappa reaching the miss rate\nDECISION G4b: FAIL\n');
    S = struct('kappa', kh, 'decision', 'FAIL');
    return;
end
[mf, rf] = rates(F, kh, Wv, c95);
[mv, rv, cell_tab] = rates(V, kh, Wv, c95);
fprintf('fit set at kappa_hat: miss %.3f / %.3f, median L^/L* %.2f / %.2f\n', mf, rf);
fprintf('validation set at kappa_hat: miss %.3f / %.3f (95 %% CI %s / %s), median L^/L* %.2f / %.2f\n', mv, ...
    ci_txt(mv(1), numel(V.L)), ci_txt(mv(2), numel(V.L)), rv);
for gi = 1:ng
    Vg = subset(V, V.g == gi);
    if ~isempty(Vg.L)
        [mg, rg] = rates(Vg, kh, Wv, c95);
        fprintf('  validation group %d (%d flights): miss %.3f / %.3f, median L^/L* %.2f / %.2f\n', gi, numel(Vg.L), mg, rg);
    end
end
fprintf('per validation cell (miss W20, miss W50, median ratio W20, W50, flights):\n');
for i = 1:size(cell_tab, 1)
    fprintf('  %-28s %.2f %.2f %.2f %.2f %d\n', V.tags{i}, cell_tab(i, :));
end
ok = all(mv <= miss_max) && all(rv >= ratio_min);
fprintf('DECISION G4b: %s\n', ifelse(ok, 'PASS', 'FAIL'));
S = struct('kappa', kh, 'miss_val', mv, 'ratio_val', rv, 'decision', ifelse(ok, 'PASS', 'FAIL'));
end

function D = collect(od, s, Wv)
% E1h's flights of a set: per flight the true L*, the branch distance, the 1 Hz time, distance and P_pos.
[conds, s0, ~, cells] = s.cells_fn();
seeds = s.seeds;
if isempty(seeds)
    seeds = s0;
end
H = conds(1).horizon;
D = struct('L', {{}}, 'cell', [], 'tags', {{}}, 'sm', []);
for ic = 1:numel(cells)
    c = cells(ic);
    D.tags{ic} = sprintf('%s_v%d_%s', c.wind, round(c.speed), c.model);
    for is = 1:numel(seeds)
        f = fullfile(od, sprintf('%s_%s_v%d_%s_Y0_cle1h_%d.mat', s.set, c.wind, round(c.speed), c.model, seeds(is)));
        if ~exist(f, 'file')
            continue;
        end
        Z = load(f);
        if ~isfield(Z.r, 'mis')
            continue;
        end
        S0 = Z.r.mis.S0(1);
        e = S0.env;
        if isempty(e.t) || ~isfield(e, 'dn0') || isempty(e.dn0)
            continue;
        end
        j = find(strcmp(Z.r.bank, 'e1h'), 1);
        td = S0.diverged - Z.r.t_loss;
        Lt = NaN(1, numel(Wv));
        cen = false(1, numel(Wv));
        for q = 1:numel(Wv)
            [Lt(q), cen(q)] = first_cross([0, e.t], [0, e.d], [0, e.e(j + 1, :)], Wv(q)/2, td);
        end
        Pp = e.Pp(3*j + (1:3), :);
        lam = (Pp(1, :) + Pp(3, :))/2 + sqrt(((Pp(1, :) - Pp(3, :))/2).^2 + Pp(2, :).^2);
        D.L{end + 1} = struct('Lt', Lt, 'cen', cen, 't', e.t, 'd', e.d, 'lam', lam, 'dmax', e.d(end));
        D.cell(end + 1) = ic;
        D.sm(end + 1) = sqrt(mean(e.dn0));   % the vehicle's own measured per-sample sigma at the loss (no truth)
    end
end
end

function [m, r, tab] = rates(D, k, Wv, c95)
% Pooled miss rate and median L^ / L* at the covariance scales k (group x W; D.g the group of each flight);
% per-cell table.
n = numel(D.L);
miss = false(n, numel(Wv));
rat = NaN(n, numel(Wv));
for i = 1:n
    f = D.L{i};
    for q = 1:numel(Wv)
        rad = sqrt(k(D.g(i), q)*c95*f.lam);
        Lh = first_cross([0, f.t], [0, f.d], [0, rad], Wv(q)/2, NaN);
        if isnan(Lh)
            Lh = f.dmax;            % never predicted unsafe within the branch
        end
        if f.cen(q)
            miss(i, q) = false;     % the truth L* lies beyond the branch and L^ is capped at the branch: no miss
        else
            miss(i, q) = Lh > f.Lt(q);
            rat(i, q) = max(Lh, 1)/max(f.Lt(q), 1);
        end
    end
end
m = mean(miss, 1);
r = [median(rat(isfinite(rat(:, 1)), 1)), median(rat(isfinite(rat(:, 2)), 2))];
nc = numel(D.tags);
tab = NaN(nc, 5);
for ic = 1:nc
    kk = D.cell == ic;
    if any(kk)
        r1 = rat(kk, 1);
        r2 = rat(kk, 2);
        tab(ic, :) = [mean(miss(kk, 1)), mean(miss(kk, 2)), median(r1(isfinite(r1))), median(r2(isfinite(r2))), sum(kk)];
    end
end
end

function E = subset(D, k)
% The flights k of a set.
E = D;
E.L = D.L(k);
E.cell = D.cell(k);
E.sm = D.sm(k);
E.g = D.g(k);
end

function [L, cen] = first_cross(t, d, e, eps, td)
% Distance at the first crossing of eps (linear interpolation); a divergence at td ends it; NaN (censored)
% if never crossed.
cen = false;
j = find(e > eps, 1);
if isempty(j)
    if isfinite(td)
        L = d(find(t <= max(td, 0), 1, 'last'));
    else
        L = NaN;
        cen = true;
    end
    return;
end
a = (eps - e(j - 1))/(e(j) - e(j - 1));
L = d(j - 1) + a*(d(j) - d(j - 1));
end

function s = ci_txt(p, n)
% Wilson 95 % interval of a proportion.
z = 1.96;
c = (p + z^2/(2*n))/(1 + z^2/n);
h = z*sqrt(p*(1 - p)/n + z^2/(4*n^2))/(1 + z^2/n);
s = sprintf('[%.3f, %.3f]', max(c - h, 0), min(c + h, 1));
end

function s = ifelse(c, a, b)
if c
    s = a;
else
    s = b;
end
end
