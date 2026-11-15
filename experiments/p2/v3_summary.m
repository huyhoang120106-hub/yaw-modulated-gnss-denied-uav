function S = v3_summary(od, set, seeds)
%V3_SUMMARY Stage V3 (analysis/staged/env/V3_criteria.md): with the real coloured vibration (V1), E1k (block-rate
%   fusion) against E1h; E1j and E0 reported. Optional set (default 'v3') and seeds (default V3_CELLS seeds).
%   Safe distance L*_W as G3d (W = 20, 50 m). Noise-estimate accuracy per flight (evaluation only): the
%   member's estimate at the loss (env.dn0) against the truth long-run variance at the 0.2 s block of the
%   replayed vehicle (data/vib_real.csv, per axis) plus the datasheet white variance; |log ratio|, mean of axes.
%   ACCEPT E1k if (a) no core cell and W has E1k / E1h with its CI below 1, and (b) either >= 2 core cells
%   have it above 1 at both W, or the paired difference of the noise-estimate error (E1k - E1h) has its
%   bootstrap 95 % CI below 0; and no file is missing. Else REJECT (E1h stays). E1k's estimate is compared
%   as the per-sample equivalent (n_blk x its block-mean variance), as E1h's.
if nargin < 1 || isempty(od)
    od = fullfile('results', 'env');
end
if nargin < 2 || isempty(set)
    set = 'v3';
end
root = add_project_paths();
addpath(fullfile(root, 'checks'));
[conds, s0, ~, cells, mains, core] = v3_cells();
if nargin < 3 || isempty(seeds)
    seeds = s0;
end
p = params_default();
s_nom2 = p.imu.acc.noise_density^2/p.sim.dt_filter;   % SOURCE: datasheet white variance per sample (as E1G_PARAMS)
T = textscan(fileread(fullfile(root, 'data', 'vib_real.csv')), '%f %f %f', 'Delimiter', ',', 'HeaderLines', 1);
nv = max(T{1});
V40 = zeros(2, nv);
for i = 1:nv
    h = [T{2}(T{1} == i).'; T{3}(T{1} == i).'];
    nb = floor(size(h, 2)/40);
    V40(:, i) = 40*var(squeeze(mean(reshape(h(:, 1:nb*40), 2, 40, nb), 2)), 0, 2) + s_nom2;
end
H = conds(1).horizon;
Wv = [20 50];                       % [m] CHECK: stage P2 corridor widths (as G3d)
epsm = Wv/2;                        % [m] CHECK: violation = position error > W / 2 (P2)
Bb = 2000;                          % [-] CHECK: bootstrap resamples
bseed = 92301;                      % [-] CHECK: bootstrap stream (the block's first seed)
names = {'E1k', 'E1h', 'E1j', 'E0'};
Lfloor = 1;                         % [m] CHECK: L* floor for the log ratio (as G3d)
nc = numel(cells);
ns = numel(seeds);
nm = numel(mains);
D = NaN(nc, ns, nm, numel(epsm));
Tt = NaN(nc, ns, nm, numel(epsm));
NE = NaN(nc, ns, nm);
VV = NaN(nc, ns);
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
            [Tt(ic, is, im, :), D(ic, is, im, :)] = t_eps(e.t, e.d, v, epsm, H, td);
            if isfield(Z.r.params, 'vr_vehicle')
                VV(ic, is) = Z.r.params.vr_vehicle;
                if isfield(e, 'dn0') && ~isempty(e.dn0) && im <= 3
                    NE(ic, is, im) = mean(abs(log(e.dn0(:)./V40(:, Z.r.params.vr_vehicle))));
                end
            end
        end
    end
end
miss = sum(Mi(:));
fprintf('V3 [%s]: real coloured vibration; E1k (block-rate fusion) against E1h; E1j, E0 reported; seeds %d-%d, %d s branch\n', ...
    set, seeds(1), seeds(end), H);
fprintf('missing files: %d; infeasible flights: %d\n', miss, sum(In(:)));
for m = 1:nm
    fprintf('  %-4s lost control before / after the loss: %d / %d\n', names{m}, sum(sum(DV(:, :, m, 1))), sum(sum(DV(:, :, m, 2))));
end
a = reshape(NE(core, :, 1), [], 1);
b = reshape(NE(core, :, 2), [], 1);
k = isfinite(a) & isfinite(b);
a = a(k);
b = b(k);
okN = false;
if numel(a) >= 2
    rs = rand_stream(bseed);
    dd = zeros(Bb, 1);
    for r = 1:Bb
        ix = 1 + floor(stream_rand(rs, numel(a), 1)*numel(a));
        dd(r) = median(a(ix)) - median(b(ix));
    end
    ci = [qtl(dd, 0.025), qtl(dd, 0.975)];
    okN = ci(2) < 0;
    fprintf('\nnoise-estimate error |log(estimate / truth long-run)| (%d pairs): median E1k %.2f (x%.2f), E1h %.2f (x%.2f); difference %+.2f, 95 %% CI [%+.2f, %+.2f]\n', ...
        numel(a), median(a), exp(median(a)), median(b), exp(median(b)), median(a) - median(b), ci);
end
fprintf('\n');
up = false(nc, numel(Wv));
dn = false(nc, numel(Wv));
for ic = 1:nc
    vv = VV(ic, isfinite(VV(ic, :)));
    fprintf('%s%s; vehicles drawn: %s\n', tags{ic}, ifelse(any(core == ic), '  (core)', ''), mat2str(unique(vv)));
    for q = 1:numel(Wv)
        Dq = squeeze(D(ic, :, :, q));
        Tq = squeeze(Tt(ic, :, :, q));
        md = arrayfun(@(m) nmedian(Dq(:, m)), 1:nm);
        R = hlr(Dq(:, 1), Dq(:, 2), Tq(:, 1), Tq(:, 2), H, Lfloor);
        up(ic, q) = R.lo > 1;
        dn(ic, q) = R.hi < 1;
        R2 = hlr(Dq(:, 2), Dq(:, 4), Tq(:, 2), Tq(:, 4), H, Lfloor);
        R3 = hlr(Dq(:, 1), Dq(:, 4), Tq(:, 1), Tq(:, 4), H, Lfloor);
        R4 = hlr(Dq(:, 3), Dq(:, 2), Tq(:, 3), Tq(:, 2), H, Lfloor);
        fprintf('  W %2d m: median L* [m] E1k %.0f, E1h %.0f, E1j %.0f, E0 %.0f; E1k / E1h %.2f [%.2f, %.2f] (%d)%s; E1h / E0 %.2f [%.2f, %.2f]; E1k / E0 %.2f [%.2f, %.2f]; E1j / E1h %.2f [%.2f, %.2f]\n', ...
            Wv(q), md, R.hl, R.lo, R.hi, R.n, ifelse(up(ic, q), ' up', ifelse(dn(ic, q), ' DOWN', '')), R2.hl, R2.lo, R2.hi, ...
            R3.hl, R3.lo, R3.hi, R4.hl, R4.lo, R4.hi);
    end
end
okA = ~any(any(dn(core, :)));
okB = sum(all(up(core, :), 2)) >= 2 || okN;
ok = okA && okB && miss == 0;
fprintf('\n(a) core cells x W with E1k below E1h: %d; (b) cells with E1k above E1h at both W: %d, noise-error CI below 0: %s; missing %d\n', ...
    sum(sum(dn(core, :))), sum(all(up(core, :), 2)), ifelse(okN, 'yes', 'no'), miss);
fprintf('DECISION V3: %s\n', ifelse(ok, 'ACCEPT E1k', 'REJECT (E1h stays)'));
S = struct('tags', {tags}, 'names', {names}, 'D', D, 'T', Tt, 'NE', NE, 'VV', VV, 'DV', DV, 'up', up, 'dn', dn, ...
    'decision', ifelse(ok, 'ACCEPT', 'REJECT'));
end

function y = qtl(x, p)
% Quantile p of x (linear interpolation between order statistics; base MATLAB, no toolbox).
x = sort(x(:));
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
