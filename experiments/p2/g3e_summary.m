function S = g3e_summary(od, set_new, set_old, seeds)
%G3E_SUMMARY Stage G3e (analysis/staged/env/G3e_criteria.md): as G3D_SUMMARY with the competitor set of
%   2026-11-15: E0, A2, Crocoll's quadrotor VDM, IAE (R only / Q only, each in two readings) and VB-AKF
%   (two readings). Files of the new flyers from set_new (default 'g3e'), those of E0, A2, E1g and
%   E0+noise from set_old (default 'g3d', the G3d flights; G3E_CELLS reuse). Optional seeds (default
%   G3E_CELLS seeds): the pilot uses its own (both sets may then be the pilot's).
%   Safe distance L*_W as G3d (W = 20, 50 m; a loss of control before the loss: L* = 0 for that
%   estimator only, floored at 1 m in the log ratio). Per core cell and W: the best competitor is the one
%   of the nine competitor flyers with the largest median L*_W; PASS if the paired Hodges-Lehmann ratio
%   L*_W(E1g) / L*_W(best) has a 95 % CI above 1. DECISION G3e: every core cell passes at both W and no
%   file of the ten decision flyers is missing. Pre-declared secondary readout G3e-hv: the same on the
%   core cells at 0.85 and 2.2 m/s^2 only. E0+noise (ablation) is reported only.
if nargin < 1 || isempty(od)
    od = fullfile('results', 'env');
end
if nargin < 2 || isempty(set_new)
    set_new = 'g3e';
end
if nargin < 3 || isempty(set_old)
    set_old = 'g3d';
end
root = add_project_paths();
addpath(fullfile(root, 'checks'));
[~, s0, ~, cells, mains, core, reuse] = g3e_cells();
c3 = g3d_cells();
if nargin < 4 || isempty(seeds)
    seeds = s0;
end
H = c3(1).horizon;
Wv = [20 50];                       % [m] CHECK: stage P2 corridor widths (as G3d)
epsm = Wv/2;                        % [m] CHECK: violation = position error > W / 2 (P2)
names = {'E0', 'A2', 'Crocoll', 'IAE-R', 'IAE-R(s)', 'IAE-Q', 'IAE-Q(s)', 'VB', 'VB(s)', 'E1g', 'E0+noise'};
ncmp = 9;                           % CHECK: flyers 1..9 are the competitors
ie = 10;                            % E1g
ia = 11;                            % E0+noise (ablation, reported only)
fam = {1, 2, 3, [4 5 6 7], [8 9]};   % families for the per-family readout: E0, A2, Crocoll, IAE, VB
famn = {'E0', 'A2', 'Crocoll', 'IAE', 'VB-AKF'};
Lfloor = 1;                         % [m] CHECK: L* floor for the log ratio (as G3d)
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
        set = set_new;
        if reuse(im)
            set = set_old;
        end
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
miss = sum(sum(Mi(:, 1:ie)));
fprintf('G3e [%s + %s]: safe distance in closed loop (each flies its own flight; competitors as their sources), seeds %d-%d, %d s branch\n', ...
    set_new, set_old, seeds(1), seeds(end), H);
fprintf('missing files: %d of the decision flyers (%d of E0+noise); infeasible flights: %d\n', miss, ...
    sum(Mi(:, ia)), sum(In(:)));
for m = 1:nm
    fprintf('  %-9s lost control before / after the loss: %d / %d (L* = 0 / ends at that time)\n', names{m}, ...
        sum(sum(DV(:, :, m, 1))), sum(sum(DV(:, :, m, 2))));
end
fprintf('\n');
pass = false(nc, numel(Wv));
for ic = 1:nc
    fprintf('%s%s\n', tags{ic}, ifelse(any(core == ic), '  (core)', '  (reported)'));
    for q = 1:numel(Wv)
        Dq = squeeze(D(ic, :, :, q));
        Tq = squeeze(T(ic, :, :, q));
        md = arrayfun(@(m) nmedian(Dq(:, m)), 1:nm);
        [~, ib] = max(md(1:ncmp));
        fprintf('  W %2d m: median L* [m]', Wv(q));
        nmd = [names; num2cell(md)];
        fprintf(' %s %.0f,', nmd{:});
        fprintf(' best competitor %s\n', names{ib});
        for m = 1:ncmp
            R = hlr(Dq(:, ie), Dq(:, m), Tq(:, ie), Tq(:, m), H, Lfloor);
            tagm = '';
            if m == ib
                pass(ic, q) = R.lo > 1;
                tagm = sprintf('  -> %s', ifelse(pass(ic, q), 'PASS', 'FAIL'));
            end
            fprintf('    E1g / %-9s HL %.2f [%.2f, %.2f] (%d pairs)%s\n', names{m}, R.hl, R.lo, R.hi, R.n, tagm);
        end
        for f = 1:numel(fam)
            [~, j] = max(md(fam{f}));
            fprintf('    family %-7s best member %s\n', famn{f}, names{fam{f}(j)});
        end
        R = hlr(Dq(:, ia), Dq(:, 1), Tq(:, ia), Tq(:, 1), H, Lfloor);
        fprintf('    ablation: E0+noise / E0 HL %.2f [%.2f, %.2f]', R.hl, R.lo, R.hi);
        R = hlr(Dq(:, ie), Dq(:, ia), Tq(:, ie), Tq(:, ia), H, Lfloor);
        fprintf('; E1g / E0+noise HL %.2f [%.2f, %.2f] (reported only)\n', R.hl, R.lo, R.hi);
    end
end
hv = core(~cellfun(@isempty, regexp({cells(core).model}, 'vp(085|220)$', 'once')));
ok = all(all(pass(core, :))) && miss == 0;
okhv = all(all(pass(hv, :))) && miss == 0;
fprintf('\ncore cells passing at W 20 / W 50: %d / %d of %d; missing files %d\n', sum(pass(core, 1)), ...
    sum(pass(core, 2)), numel(core), miss);
fprintf('DECISION G3e: %s\n', ifelse(ok, 'PASS', 'FAIL'));
fprintf('secondary G3e-hv (core cells at 0.85 and 2.2 m/s^2, %d cells): %d / %d passing; %s\n', numel(hv), ...
    sum(pass(hv, 1)), sum(pass(hv, 2)), ifelse(okhv, 'PASS', 'FAIL'));
S = struct('tags', {tags}, 'names', {names}, 'D', D, 'T', T, 'DV', DV, 'pass', pass, ...
    'decision', ifelse(ok, 'PASS', 'FAIL'), 'hv', ifelse(okhv, 'PASS', 'FAIL'));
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
