function S = sc_summary(od, set, seeds, cellsfn)
%SC_SUMMARY Stage SC (analysis/staged/env/SC_criteria.md): scouting E1h against IAE-R and VB-AKF. Per cell and W:
%   medians of L* (as G3d), E1h / each competitor (paired HL, 95 % CI). Diagnostics per cell and flyer (medians):
%   the wind error at the loss |w_hat - w_true| (env.ewl, truth for logging), the O1 velocity error at the loss
%   |v0| (fit t = 1-10 s), the accelerometer noise std the filter used at the loss (E1h: sqrt of env.ram0; IAE /
%   VB: sqrt of their adapted R, env.akf.R_am), the gust-state std per step and time constant (env.gust0), the
%   position std at 60 s after the loss (env.Pp), the speed faults (as G3f).
%   cellsfn (optional): take the cells from that cells function instead of SC_CELLS (stage CE diagnosis:
%   @g3f_cells, G3f's six cells with the low vibration, and G3f's seeds unless seeds is given; the flyers stay
%   SC's five, all flown in G3f).
if nargin < 1 || isempty(od)
    od = fullfile('results', 'env');
end
if nargin < 2 || isempty(set)
    set = 'sc';
end
root = add_project_paths();
addpath(fullfile(root, 'checks'));
[conds, s0, ~, cells, mains] = sc_cells();
if nargin >= 4 && ~isempty(cellsfn)
    [~, s0, ~, cells] = cellsfn();  % its cells and, unless given, its seeds
end
if nargin < 3 || isempty(seeds)
    seeds = s0;
end
H = conds(1).horizon;
Wv = [20 50];
epsm = Wv/2;
Lfloor = 1;
names = {'IAE-R', 'IAE-R(s)', 'VB', 'VB(s)', 'E1h'};
ie = 5;
nc = numel(cells);
ns = numel(seeds);
nm = numel(mains);
D = NaN(nc, ns, nm, 2);
T = NaN(nc, ns, nm, 2);
G = NaN(nc, ns, nm, 7);             % ewl, v0, R std, gust std per step, gust tau, pos std at 60 s, speed
SF = zeros(nc, nm);
Mi = 0;
tags = cell(1, nc);
for ic = 1:nc
    c = cells(ic);
    tags{ic} = sprintf('%s_%s', c.wind, c.model);
    for im = 1:nm
        for is = 1:ns
            f = fullfile(od, sprintf('%s_%s_v%d_%s_Y0_cl%s_%d.mat', set, c.wind, round(c.speed), c.model, ...
                mains(im).name, seeds(is)));
            if ~exist(f, 'file')
                Mi = Mi + 1;
                continue;
            end
            Z = load(f);
            if ~isfield(Z.r, 'mis') || isempty(Z.r.mis.S0(1).env.t)
                continue;
            end
            S0 = Z.r.mis.S0(1);
            e = S0.env;
            td = S0.diverged - Z.r.t_loss;
            ks = e.t <= 30;
            vg = median(diff([0, e.d(ks)])./diff([0, e.t(ks)]));
            if ~(isfinite(td) && td < 0) && abs(vg/c.speed - 1) > 0.5
                td = -1;                    % speed fault (as G3f)
                SF(ic, im) = SF(ic, im) + 1;
            end
            j = find(strcmp(Z.r.bank, mains(im).name), 1);
            [T(ic, is, im, :), D(ic, is, im, :)] = t_eps(e.t, e.d, e.e(j + 1, :), epsm, H, td);
            g = NaN(1, 7);
            if isfield(e, 'ewl') && ~isempty(e.ewl)
                g(1) = norm(e.ewl);
            end
            k = e.t >= 1 & e.t <= 10;
            if sum(k) >= 4
                tt = e.t(k).';
                B = [ones(numel(tt), 1), tt, tt.^2/2]\(e.ev(2*j + (1:2), k).');
                g(2) = norm(B(2, :));
            end
            if isfield(e, 'akf') && ~isempty(e.akf) && ~isempty(e.akf.R_am)
                g(3) = sqrt(mean(e.akf.R_am(1:2)));
            elseif isfield(e, 'ram0') && ~isempty(e.ram0)
                g(3) = sqrt(mean(e.ram0));
            end
            if isfield(e, 'gust0') && ~isempty(e.gust0)
                g(4) = sqrt(e.gust0(1));
                g(5) = e.gust0(2);
            end
            k60 = find(e.t >= 60, 1);
            if ~isempty(k60)
                P = e.Pp(3*j + (1:3), k60);
                g(6) = sqrt((P(1) + P(3))/2 + sqrt(((P(1) - P(3))/2)^2 + P(2)^2));
            end
            g(7) = vg;
            G(ic, is, im, :) = g;
        end
    end
end
fprintf('SC [%s]: E1h against IAE-R and VB-AKF, real vibration, %d cells, seeds %d-%d; missing %d\n', set, nc, ...
    seeds(1), seeds(end), Mi);
fprintf('speed faults per flyer: %s\n', mat2str(sum(SF, 1)));
for ic = 1:nc
    fprintf('%s\n', tags{ic});
    for q = 1:2
        Dq = squeeze(D(ic, :, :, q));
        Tq = squeeze(T(ic, :, :, q));
        md = arrayfun(@(m) nmedian(Dq(:, m)), 1:nm);
        nmd = [names; num2cell(md)];
        fprintf('  W %2d m: median L* [m]', Wv(q));
        fprintf(' %s %.0f,', nmd{:});
        fprintf('\n');
        for m = 1:4
            R = hlr(Dq(:, ie), Dq(:, m), Tq(:, ie), Tq(:, m), H, Lfloor);
            fprintf('    E1h / %-8s HL %.2f [%.2f, %.2f] (%d)%s\n', names{m}, R.hl, R.lo, R.hi, R.n, ...
                ifelse(R.hi < 1, '  E1h BEHIND', ifelse(R.lo > 1, '  E1h ahead', '')));
        end
    end
    fprintf('  diagnostics (median): flyer: wind err at loss [m/s] | |v0| [m/s] | R std [m/s^2] | gust std/step, tau [s] | pos std at 60 s [m] | speed [m/s]\n');
    for m = 1:nm
        gm = arrayfun(@(k) nmedian(G(ic, :, m, k).'), 1:7);
        fprintf('    %-8s %.2f | %.2f | %.3f | %.4f, %.1f | %.1f | %.2f\n', names{m}, gm);
    end
end
S = struct('tags', {tags}, 'names', {names}, 'D', D, 'T', T, 'G', G, 'SF', SF);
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
