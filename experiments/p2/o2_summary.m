function S = o2_summary(od, set, seeds)
%O2_SUMMARY Stage O2 (analysis/staged/env/O2_criteria.md): E1h against E1g (and E0+noise, reported).
%   Optional set (file prefix, default 'o2') and seeds (default O2_CELLS seeds): the pilot uses its own.
%   Safe distance L*_W as G3d (W = 20, 50 m; a loss of control before the loss: L* = 0, floored at 1 m in
%   the log ratio). Per core cell and W: paired HL ratio L*_W(E1h) / L*_W(E1g) with 95 % CI. ACCEPT E1h
%   if (a) at both 0.15 m/s^2 cells and both W the CI is above 1, and (b) in no core cell and W the CI
%   is below 1, and no file is missing; else REJECT (E1g stays). Also printed: E1h / E0+noise, the
%   velocity error at the loss |v0| (O1 fit, t = 1-10 s) of E1h / E1g, and E1h's measured gust model.
if nargin < 1 || isempty(od)
    od = fullfile('results', 'env');
end
if nargin < 2 || isempty(set)
    set = 'o2';
end
root = add_project_paths();
addpath(fullfile(root, 'checks'));
[conds, s0, ~, cells, mains, core] = o2_cells();
if nargin < 3 || isempty(seeds)
    seeds = s0;
end
H = conds(1).horizon;
Wv = [20 50];                       % [m] CHECK: stage P2 corridor widths (as G3d)
epsm = Wv/2;                        % [m] CHECK: violation = position error > W / 2 (P2)
T_fit = 10;                         % [s] CHECK: O1 fit window for |v0|
names = {'E1h', 'E1g', 'E0+noise'};
Lfloor = 1;                         % [m] CHECK: L* floor for the log ratio (as G3d)
nc = numel(cells);
ns = numel(seeds);
nm = numel(mains);
D = NaN(nc, ns, nm, numel(epsm));
T = NaN(nc, ns, nm, numel(epsm));
V0 = NaN(nc, ns, nm);
GW = NaN(nc, ns, 2);
DV = zeros(nc, ns, nm, 2);
Mi = zeros(nc, nm);
In = zeros(nc, nm);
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
            k = e.t >= 1 & e.t <= T_fit;
            if ~(isfinite(td) && td < T_fit) && sum(k) >= 4
                tt = e.t(k).';
                B = [ones(numel(tt), 1), tt, tt.^2/2]\(e.ev(2*j + (1:2), k).');
                V0(ic, is, im) = norm(B(2, :));
            end
            if im == 1 && isfield(e, 'e1w') && ~isempty(e.e1w)
                GW(ic, is, :) = e.e1w;
            end
        end
    end
end
miss = sum(Mi(:));
fprintf('O2 [%s]: E1h (gust sigma and tau measured) against E1g, closed loop, seeds %d-%d, %d s branch\n', set, ...
    seeds(1), seeds(end), H);
fprintf('missing files: %d; infeasible flights: %d\n', miss, sum(In(:)));
for m = 1:nm
    fprintf('  %-9s lost control before / after the loss: %d / %d\n', names{m}, sum(sum(DV(:, :, m, 1))), ...
        sum(sum(DV(:, :, m, 2))));
end
fprintf('\n');
up = false(nc, numel(Wv));          % CI above 1
dn = false(nc, numel(Wv));          % CI below 1
for ic = 1:nc
    g1 = squeeze(GW(ic, :, :));
    g1 = g1(all(isfinite(g1), 2), :);
    gtxt = 'none';
    if ~isempty(g1)
        gtxt = sprintf('sigma median %.2f [IQR %.2f-%.2f] m/s, tau median %.1f [IQR %.1f-%.1f] s (%d)', ...
            median(g1(:, 1)), qtl(g1(:, 1), 0.25), qtl(g1(:, 1), 0.75), median(g1(:, 2)), ...
            qtl(g1(:, 2), 0.25), qtl(g1(:, 2), 0.75), size(g1, 1));
    end
    fprintf('%s%s; E1h gust model at the loss: %s\n', tags{ic}, ifelse(any(core == ic), '  (core)', ''), gtxt);
    for q = 1:numel(Wv)
        Dq = squeeze(D(ic, :, :, q));
        Tq = squeeze(T(ic, :, :, q));
        md = arrayfun(@(m) nmedian(Dq(:, m)), 1:nm);
        R = hlr(Dq(:, 1), Dq(:, 2), Tq(:, 1), Tq(:, 2), H, Lfloor);
        up(ic, q) = R.lo > 1;
        dn(ic, q) = R.hi < 1;
        R3 = hlr(Dq(:, 1), Dq(:, 3), Tq(:, 1), Tq(:, 3), H, Lfloor);
        fprintf('  W %2d m: median L* [m] E1h %.0f, E1g %.0f, E0+noise %.0f; E1h / E1g HL %.2f [%.2f, %.2f] (%d)%s; E1h / E0+noise %.2f [%.2f, %.2f]\n', ...
            Wv(q), md, R.hl, R.lo, R.hi, R.n, ifelse(up(ic, q), ' up', ifelse(dn(ic, q), ' DOWN', '')), R3.hl, R3.lo, R3.hi);
    end
    a = V0(ic, :, 1);
    b = V0(ic, :, 2);
    kk = isfinite(a) & isfinite(b) & a > 0 & b > 0;
    if sum(kk) >= 5
        [~, ~, hl, ci] = wsr_hl(log(a(kk)./b(kk)));
        fprintf('  |v0| at the loss median E1h %.3f, E1g %.3f m/s; E1h / E1g %.2f [%.2f, %.2f]\n', median(a(kk)), ...
            median(b(kk)), exp(hl), exp(ci(1)), exp(ci(2)));
    end
end
lo = core(~cellfun(@isempty, regexp({cells(core).model}, 'vp015$', 'once')));
ok = all(all(up(lo, :))) && ~any(any(dn(core, :))) && miss == 0;
fprintf('\n0.15 cells with E1h above E1g (both W): %d of %d; core cells x W with E1h below E1g: %d; missing %d\n', ...
    sum(all(up(lo, :), 2)), numel(lo), sum(sum(dn(core, :))), miss);
fprintf('DECISION O2: %s\n', ifelse(ok, 'ACCEPT E1h', 'REJECT (E1g stays)'));
S = struct('tags', {tags}, 'names', {names}, 'D', D, 'T', T, 'V0', V0, 'GW', GW, 'DV', DV, 'up', up, 'dn', dn, ...
    'decision', ifelse(ok, 'ACCEPT', 'REJECT'));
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

function q = qtl(x, p)
% Quantile p of x (linear interpolation between order statistics; base MATLAB, no toolbox).
x = sort(x(:));
r = 1 + p*(numel(x) - 1);
q = x(floor(r)) + (r - floor(r))*(x(min(floor(r) + 1, numel(x))) - x(floor(r)));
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
