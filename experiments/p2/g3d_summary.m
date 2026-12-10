function S = g3d_summary(od, set, seeds)
%G3D_SUMMARY Stage G3d (analysis/staged/env/G3d_criteria.md; as G3, each competitor as its source defines it).
%   Optional set (file prefix, default 'g3d') and seeds (default G3D_CELLS seeds): the pilot uses its own.
%   Safe distance in closed loop, each estimator
%   flying its own flight. Safe distance L*_W = the true ground distance flown from the loss until the
%   flying estimator's position error first exceeds W / 2 (linear interpolation between the 1 Hz log
%   samples, as ENV1d's D_eps), W = 20 and 50 m (stage P2 corridors). Per core cell and W: the best
%   competitor is the one of E0, A2, kdall with the largest median L*_W; PASS if the paired
%   Hodges-Lehmann ratio L*_W(E1g) / L*_W(best) has a 95 % CI above 1. Decision PASS(G3): every core cell
%   passes at both W. Seeds where any of the four flights diverged before the loss are left out (as
%   ENV-G); a divergence after the loss ends the safe distance there (as ENV1d revision 1); pairs that
%   reach the end of the branch without a violation in both flights are left out.
if nargin < 1 || isempty(od)
    od = fullfile('results', 'env');
end
root = add_project_paths();
addpath(fullfile(root, 'checks'));
[conds, s0, ~, cells, mains, core] = g3d_cells();
if nargin < 2 || isempty(set)
    set = 'g3d';
end
if nargin < 3 || isempty(seeds)
    seeds = s0;
end
H = conds(1).horizon;
Wv = [20 50];                       % [m] CHECK: stage P2 corridor widths
epsm = Wv/2;                        % [m] CHECK: violation = position error > W / 2 (P2)
names = {'E0', 'A2', 'kdall', 'E1g', 'E0+noise'};
Lfloor = 1;                         % [m] CHECK: L* floor for the log ratio (a vehicle lost before the loss: L* = 0 -> 1 m)
nc = numel(cells);
ns = numel(seeds);
nm = numel(mains);
D = NaN(nc, ns, nm, numel(epsm));
T = NaN(nc, ns, nm, numel(epsm));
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
            e = Z.r.mis.S0(1).env;
            td = Z.r.mis.S0(1).diverged - Z.r.t_loss;
            if isfinite(td)
                DV(ic, is, im, 1 + (td >= 0)) = 1;
            end
            j = 1 + find(strcmp(Z.r.bank, mains(im).name), 1);   % the flying estimator's row (a bank member)
            if isempty(e.t)
                v = zeros(1, 0);
            else
                v = e.e(j, :);
            end
            [T(ic, is, im, :), D(ic, is, im, :)] = t_eps(e.t, e.d, v, epsm, H, td);
        end
    end
end
pre = false(nc, ns);                % G3c: a loss of control before the loss counts as L* = 0 for that estimator only
fprintf('G3d [%s]: safe distance in closed loop (each flies its own flight; competitors as their sources), seeds %d-%d, %d s branch\n', set, ...
    seeds(1), seeds(end), H);
fprintf('missing files: %d; infeasible flights: %d\n', sum(Mi(:)), sum(In(:)));
for m = 1:nm
    fprintf('  %-9s lost control before / after the loss: %d / %d (L* = 0 / ends at that time)\n', names{m}, ...
        sum(sum(DV(:, :, m, 1))), sum(sum(DV(:, :, m, 2))));
end
fprintf('\n');
pass = false(nc, numel(Wv));
for ic = 1:nc
    iscore = any(core == ic);
    fprintf('%s%s\n', tags{ic}, ifelse(iscore, '  (core)', '  (reported)'));
    for q = 1:numel(Wv)
        Dq = squeeze(D(ic, :, :, q));
        Tq = squeeze(T(ic, :, :, q));
        Dq(pre(ic, :), :) = NaN;
        md = arrayfun(@(m) nmedian(Dq(:, m)), 1:nm);
        [~, ib] = max(md(1:3));
        fprintf('  W %2d m: median L* [m] E0 %.0f, A2 %.0f, kdall %.0f, E1g %.0f; E0+noise %.0f; best competitor %s\n', ...
            Wv(q), md, names{ib});
        for m = 1:3
            R = hlr(Dq(:, 4), Dq(:, m), Tq(:, 4), Tq(:, m), H, Lfloor);
            tagm = '';
            if m == ib
                pass(ic, q) = R.lo > 1;
                tagm = sprintf('  -> %s', ifelse(pass(ic, q), 'PASS', 'FAIL'));
            end
            fprintf('    E1g / %-5s HL %.2f [%.2f, %.2f] (%d pairs)%s\n', names{m}, R.hl, R.lo, R.hi, R.n, tagm);
        end
        R = hlr(Dq(:, 5), Dq(:, 1), Tq(:, 5), Tq(:, 1), H, Lfloor);
        fprintf('    ablation: E0+noise / E0 HL %.2f [%.2f, %.2f]', R.hl, R.lo, R.hi);
        R = hlr(Dq(:, 4), Dq(:, 5), Tq(:, 4), Tq(:, 5), H, Lfloor);
        fprintf('; E1g / E0+noise HL %.2f [%.2f, %.2f] (reported only)\n', R.hl, R.lo, R.hi);
    end
end
ok = all(all(pass(core, :))) && sum(Mi(:)) == 0;
fprintf('\ncore cells passing at W 20 / W 50: %d / %d of %d; missing files %d\n', sum(pass(core, 1)), ...
    sum(pass(core, 2)), numel(core), sum(Mi(:)));
fprintf('DECISION G3d: %s\n', ifelse(ok, 'PASS', 'FAIL'));
S = struct('tags', {tags}, 'names', {names}, 'D', D, 'T', T, 'DV', DV, 'pass', pass, 'decision', ifelse(ok, 'PASS', 'FAIL'));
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
