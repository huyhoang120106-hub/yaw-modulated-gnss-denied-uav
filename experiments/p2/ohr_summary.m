function S = ohr_summary(od, set, seeds)
%OHR_SUMMARY Stage OHR (analysis/staged/env/OHR_criteria.md): headroom of E1h by part, from oracles, under the
%   real coloured vibration (as OH_SUMMARY, with OHR_CELLS).
%   Optional set (file prefix, default 'ohr') and seeds (default OHR_CELLS seeds): the pilot uses its own.
%   Safe distance L*_W as G3d (W = 20, 50 m). Per core cell and W: paired HL ratio L*(oracle) / L*(E1h) with
%   95 % CI: the drag oracle against E1h (the drag's headroom), the drag+wind oracle against the drag oracle (the
%   wind's headroom once the drag is right); the O1 velocity error at the loss |v0| (fit t =
%   1-10 s) per flyer. Reading per oracle (fixed before the run): HEADROOM if in >= 2 of the 6 core cells
%   the CI lower bound is above g_min at both W; AT CEILING if in every core cell and W the CI upper bound is
%   below g_min; else SMALL / UNCERTAIN.
if nargin < 1 || isempty(od)
    od = fullfile('results', 'env');
end
if nargin < 2 || isempty(set)
    set = 'ohr';
end
root = add_project_paths();
addpath(fullfile(root, 'checks'));
[conds, s0, ~, cells, mains, core] = ohr_cells();
if nargin < 3 || isempty(seeds)
    seeds = s0;
end
H = conds(1).horizon;
Wv = [20 50];                       % [m] CHECK: stage P2 corridor widths (as G3d)
epsm = Wv/2;                        % [m] CHECK: violation = position error > W / 2 (P2)
g_min = 1.15;                       % [-] CHECK: headroom worth working on: > 15 % longer safe distance
n_cells = 2;                        % [-] CHECK: in at least 2 of the 6 core cells
T_fit = 10;                         % [s] CHECK: O1 fit window for |v0|
names = {'E1h', 'drag oracle', 'drag+state oracle'};   % only the first nm are flown (OH_CELLS)
Lfloor = 1;                         % [m] CHECK: L* floor for the log ratio (as G3d)
nc = numel(cells);
ns = numel(seeds);
nm = numel(mains);
D = NaN(nc, ns, nm, numel(epsm));
T = NaN(nc, ns, nm, numel(epsm));
V0 = NaN(nc, ns, nm);
EWL = NaN(nc, ns, nm);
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
            if isfield(e, 'ewl') && ~isempty(e.ewl)
                EWL(ic, is, im) = norm(e.ewl);
            end
            k = e.t >= 1 & e.t <= T_fit;
            if ~(isfinite(td) && td < T_fit) && sum(k) >= 4
                tt = e.t(k).';
                B = [ones(numel(tt), 1), tt, tt.^2/2]\(e.ev(2*j + (1:2), k).');
                V0(ic, is, im) = norm(B(2, :));
            end
        end
    end
end
miss = sum(Mi(:));
fprintf('OHR [%s]: headroom of E1h from oracles (truth given for the measurement only), seeds %d-%d, %d s branch\n', ...
    set, seeds(1), seeds(end), H);
fprintf('missing files: %d; infeasible flights: %d\n', miss, sum(In(:)));
for m = 1:nm
    fprintf('  %-13s lost control before / after the loss: %d / %d\n', names{m}, sum(sum(DV(:, :, m, 1))), ...
        sum(sum(DV(:, :, m, 2))));
end
up = false(nc, numel(Wv), nm);      % CI lower bound above g_min
lo = false(nc, numel(Wv), nm);      % CI upper bound below g_min
fprintf('\n');
for ic = 1:nc
    fprintf('%s%s\n', tags{ic}, ifelse(any(core == ic), '  (core)', ''));
    for q = 1:numel(Wv)
        Dq = squeeze(D(ic, :, :, q));
        Tq = squeeze(T(ic, :, :, q));
        md = arrayfun(@(m) nmedian(Dq(:, m)), 1:nm);
        fprintf('  W %2d m: median L* [m]', Wv(q));
        nmd = [names(1:nm); num2cell(md)];
        fprintf(' %s %.0f,', nmd{:});
        fprintf('\n');
        for m = 2:nm
            mr = 1 + (m == 3);      % drag oracle against E1h; drag+state oracle against the drag oracle (the state's share)
            R = hlr(Dq(:, m), Dq(:, mr), Tq(:, m), Tq(:, mr), H, Lfloor);
            up(ic, q, m) = R.lo > g_min;
            lo(ic, q, m) = R.hi < g_min;
            fprintf('    %-16s / %-11s HL %.2f [%.2f, %.2f] (%d)\n', names{m}, names{mr}, R.hl, R.lo, R.hi, R.n);
        end
    end
    fprintf('  |v0| at the loss median [m/s]:');
    fprintf(' %.3f', arrayfun(@(m) nmedian(V0(ic, :, m).'), 1:nm));
    fprintf('\n');
    EW = squeeze(EWL(ic, :, :));
    if any(isfinite(EW(:)))
        fprintf('  E1h wind error at the loss |w_hat - w_true| median %.2f m/s [IQR %.2f-%.2f] (truth for logging only)\n', ...
            nmedian(EW(:, 1)), qtl(EW(isfinite(EW(:, 1)), 1), 0.25), qtl(EW(isfinite(EW(:, 1)), 1), 0.75));
    end
end
fprintf('\nreading (g_min %.2f, >= %d core cells at both W):\n', g_min, n_cells);
verdict = cell(1, nm);
for m = 2:nm
    nh = sum(all(up(core, :, m), 2));
    if nh >= n_cells
        verdict{m} = 'HEADROOM';
    elseif all(all(lo(core, :, m)))
        verdict{m} = 'AT CEILING';
    else
        verdict{m} = 'SMALL / UNCERTAIN';
    end
    fprintf('  %-13s cells with CI above %.2f at both W: %d of %d -> %s\n', names{m}, g_min, nh, numel(core), verdict{m});
end
S = struct('tags', {tags}, 'names', {names}, 'D', D, 'T', T, 'V0', V0, 'DV', DV, 'verdict', {verdict}, 'missing', miss);
end

function y = qtl(x, p)
% Quantile p of x (linear interpolation between order statistics; base MATLAB, no toolbox).
x = sort(x(:));
if isempty(x)
    y = NaN;
    return;
end
r = 1 + p*(numel(x) - 1);
y = x(floor(r)) + (r - floor(r))*(x(min(floor(r) + 1, numel(x))) - x(floor(r)));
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
