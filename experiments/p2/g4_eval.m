function S = g4_eval(od, fit, val, kgrid)
%G4_EVAL Stage G4 (analysis/staged/env/G4_criteria.md): honesty of E1h's own prediction of its safe distance,
%   from flights already flown (no new flight). fit / val: struct(set, cells_fn, seeds) of the fit set and the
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
F = collect(od, fit, Wv);
V = collect(od, val, Wv);
fprintf('G4: honesty of E1h''s predicted safe distance (covariance scale kappa); fit %s (%d flights), validation %s (%d flights)\n', ...
    fit.set, numel(F.L), val.set, numel(V.L));
[m1, r1] = rates(F, [1 1], Wv, c95);
fprintf('raw (kappa 1), fit set: miss %.3f / %.3f, median L^/L* %.2f / %.2f (W 20 / 50)\n', m1, r1);
[m1, r1] = rates(V, [1 1], Wv, c95);
fprintf('raw (kappa 1), validation set: miss %.3f / %.3f, median L^/L* %.2f / %.2f\n', m1, r1);
kh = NaN(1, numel(Wv));
for q = 1:numel(Wv)
    for kk = kgrid
        mf = rates(F, kk*ones(1, numel(Wv)), Wv, c95);
        if mf(q) <= miss_max
            kh(q) = kk;
            break;
        end
    end
end
if any(isnan(kh))
    fprintf('no kappa on the grid gives a miss rate <= %.2f on the fit set at every W\nDECISION G4: FAIL\n', miss_max);
    S = struct('kappa', kh, 'decision', 'FAIL');
    return;
end
[mf, rf] = rates(F, kh, Wv, c95);
[mv, rv, cell_tab] = rates(V, kh, Wv, c95);
fprintf('kappa_hat W 20 / 50: %.2f / %.2f (sigma x %.2f / %.2f): fit set miss %.3f / %.3f, median L^/L* %.2f / %.2f\n', ...
    kh, sqrt(kh), mf, rf);
fprintf('validation set at kappa_hat: miss %.3f / %.3f (95 %% CI %s / %s), median L^/L* %.2f / %.2f\n', mv, ...
    ci_txt(mv(1), numel(V.L)), ci_txt(mv(2), numel(V.L)), rv);
fprintf('per validation cell (miss W20, miss W50, median ratio W20, W50, flights):\n');
for i = 1:size(cell_tab, 1)
    fprintf('  %-28s %.2f %.2f %.2f %.2f %d\n', V.tags{i}, cell_tab(i, :));
end
ok = all(mv <= miss_max) && all(rv >= ratio_min);
fprintf('DECISION G4: %s\n', ifelse(ok, 'PASS', 'FAIL'));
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
D = struct('L', {{}}, 'cell', [], 'tags', {{}});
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
        if isempty(e.t)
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
    end
end
end

function [m, r, tab] = rates(D, k, Wv, c95)
% Pooled miss rate and median L^ / L* at the covariance scales k (one per W); per-cell table.
n = numel(D.L);
miss = false(n, numel(Wv));
rat = NaN(n, numel(Wv));
for i = 1:n
    f = D.L{i};
    for q = 1:numel(Wv)
        rad = sqrt(k(q)*c95*f.lam);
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
