function S = ab_summary(od, set_g, set_a, seeds)
%AB_SUMMARY Stage AB (analysis/staged/env/AB_criteria.md): ablation of E1h on G3f's own flights (diagnosis, no
%   gate). Reads the ten G3f flyers (set set_g, default 'g3f') and the two ablations (set set_a, default 'ab';
%   e1hg = E1h without its gust measurement, e1hn = E1h without its noise awareness) on the same cells and seeds.
%   L*_W as G3F_SUMMARY (speed fault: L* = 0). Per cell and W, paired HL ratios with 95 % CIs: each ablation / E1h
%   and each ablation / the best competitor. A part of E1h HURTS in a cell and W if (E1h without it) / E1h has its
%   CI lower bound above 1, HELPS if its CI upper bound is below 1, else NEUTRAL.
if nargin < 1 || isempty(od)
    od = fullfile('results', 'env');
end
if nargin < 2 || isempty(set_g)
    set_g = 'g3f';
end
if nargin < 3 || isempty(set_a)
    set_a = 'ab';
end
root = add_project_paths();
addpath(fullfile(root, 'checks'));
[conds, s0, ~, cells, mg] = g3f_cells();
[~, ~, ~, ~, mc] = ab_cells();
if nargin < 4 || isempty(seeds)
    seeds = s0;
end
H = conds(1).horizon;
Wv = [20 50];                       % [m] CHECK: corridor widths (as G3d)
Lfloor = 1;                         % [m] CHECK: L* floor of the log ratio (as G3d)
sp_tol = 0.5;                       % [-] CHECK: speed fault as G3f
sp_T = 30;                          % [s] CHECK: speed fault window as G3f
names = {'E0', 'A2', 'Crocoll', 'IAE-R', 'IAE-R(s)', 'IAE-Q', 'IAE-Q(s)', 'VB', 'VB(s)', 'E1h', 'E1h-no-gust', 'E1h-no-noise'};
fly = [repmat({set_g}, 1, numel(mg)), repmat({set_a}, 1, numel(mc))];
mn = [{mg.name}, {mc.name}];
nm = numel(mn);
ncmp = 9;
ie = 10;
ia = [11 12];
nc = numel(cells);
ns = numel(seeds);
D = NaN(nc, ns, nm, 2);
T = NaN(nc, ns, nm, 2);
DV = zeros(nc, nm, 2);
Mi = zeros(nc, nm);
tags = cell(1, nc);
for ic = 1:nc
    c = cells(ic);
    tags{ic} = sprintf('%s_v%d_%s', c.wind, round(c.speed), c.model);
    for im = 1:nm
        for is = 1:ns
            f = fullfile(od, sprintf('%s_%s_Y0_cl%s_%d.mat', fly{im}, tags{ic}, mn{im}, seeds(is)));
            if ~exist(f, 'file')
                Mi(ic, im) = Mi(ic, im) + 1;
                continue;
            end
            Z = load(f);
            if ~isfield(Z.r, 'mis')
                Mi(ic, im) = Mi(ic, im) + 1;
                continue;
            end
            S0 = Z.r.mis.S0(1);
            e = S0.env;
            td = S0.diverged - Z.r.t_loss;
            if ~isempty(e.t) && ~(isfinite(td) && td < 0)
                ks = e.t <= sp_T;
                vg = median(diff([0, e.d(ks)])./diff([0, e.t(ks)]));
                if abs(vg/c.speed - 1) > sp_tol
                    td = -1;        % speed fault (G3f)
                end
            end
            if isfinite(td)
                DV(ic, im, 1 + (td >= 0)) = DV(ic, im, 1 + (td >= 0)) + 1;
            end
            j = find(strcmp(Z.r.bank, mn{im}), 1);
            if isempty(e.t)
                v = zeros(1, 0);
            else
                v = e.e(j + 1, :);
            end
            [T(ic, is, im, :), D(ic, is, im, :)] = t_eps(e.t, e.d, v, Wv/2, H, td);
        end
    end
end
fprintf('AB [%s + %s]: ablation of E1h on G3f''s flights, seeds %d-%d (diagnosis, no gate)\n', set_g, set_a, seeds(1), seeds(end));
fprintf('missing files per flyer: %s\n', mat2str(sum(Mi, 1)));
for m = 1:nm
    fprintf('  %-11s lost control before / after the loss (incl. speed faults): %d / %d\n', names{m}, ...
        sum(DV(:, m, 1)), sum(DV(:, m, 2)));
end
eff = cell(nc, 2, 2);                % per cell, W, ablation: HURTS / HELPS / NEUTRAL (the part's effect)
pn = {'gust measurement', 'noise awareness'};
for ic = 1:nc
    fprintf('\n%s\n', tags{ic});
    for q = 1:2
        Dq = squeeze(D(ic, :, :, q));
        Tq = squeeze(T(ic, :, :, q));
        md = arrayfun(@(m) nmedian(Dq(:, m)), 1:nm);
        [~, ib] = max(md(1:ncmp));
        nmd = [names; num2cell(md)];
        fprintf('  W %2d m: median L* [m]', Wv(q));
        fprintf(' %s %.0f,', nmd{:});
        fprintf(' best competitor %s\n', names{ib});
        pr = @(s, R) fprintf('    %-30s HL %.2f [%.2f, %.2f] (%d)\n', s, R.hl, R.lo, R.hi, R.n);
        pr(sprintf('E1h / best (%s)', names{ib}), hlr(Dq(:, ie), Dq(:, ib), Tq(:, ie), Tq(:, ib), H, Lfloor));
        for a = 1:2
            R = hlr(Dq(:, ia(a)), Dq(:, ie), Tq(:, ia(a)), Tq(:, ie), H, Lfloor);
            pr(sprintf('%s / E1h', names{ia(a)}), R);
            pr(sprintf('%s / best', names{ia(a)}), hlr(Dq(:, ia(a)), Dq(:, ib), Tq(:, ia(a)), Tq(:, ib), H, Lfloor));
            if R.lo > 1
                eff{ic, q, a} = 'HURTS';
            elseif R.hi < 1
                eff{ic, q, a} = 'HELPS';
            else
                eff{ic, q, a} = 'NEUTRAL';
            end
        end
    end
end
fprintf('\nSUMMARY: effect of each part of E1h (W 20 / W 50)\n');
for ic = 1:nc
    fprintf('  %-26s gust measurement %s / %s; noise awareness %s / %s\n', tags{ic}, eff{ic, 1, 1}, eff{ic, 2, 1}, ...
        eff{ic, 1, 2}, eff{ic, 2, 2});
end
S = struct('tags', {tags}, 'names', {names}, 'D', D, 'T', T, 'effect', {eff});
end

function R = hlr(a, b, ta, tb, H, Lf)
% As G3F_SUMMARY: paired HL ratio a / b with 95 % CI; pairs censored at H in both left out; floored at 1 m.
a(a < Lf) = Lf;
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
% As G3F_SUMMARY: first crossing of eps (linear interpolation), censored at H; a divergence ends the branch.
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
