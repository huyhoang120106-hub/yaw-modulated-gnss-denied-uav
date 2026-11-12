function S = envg_summary()
%ENVG_SUMMARY Stage ENV-G pilot readings (analysis/staged/env/ENVG_criteria.md) from results/env/envg_*.
%   Members compared: E0 (main), kdall, khg4, khgm. Prints the readings and the pre-registered decision;
%   writes results/env/envg_summary.mat.
root = add_project_paths();
addpath(fullfile(root, 'checks'));
od = fullfile(root, 'results', 'env');
[conds, seeds, e_stop, fac] = envg_cells();
H = conds(1).horizon;
epsm = [25 50 100];             % [m] CHECK: ENV-G criteria
tq = [60 120 300];              % [s] CHECK: ENV-G criteria
k_chi = 2.448;                  % [-] CHECK: 95 % radius of a 2-D Gaussian (as ENV1c B)
lim = struct('d50_kdall', 1.00, 'e300_kdall', 1.15, 'd50_e0', 1.30, 'e300_e0', 0.80, 'cov', 0.80);   % CHECK
names = {'E0', 'kdall', 'khg4', 'khgm'};
nc = numel(conds);
ns = numel(seeds);
nm = numel(names);
T = NaN(nc, ns, nm, numel(epsm));
D = NaN(nc, ns, nm, numel(epsm));
E = NaN(nc, ns, nm, numel(tq));
A = NaN(nc, ns, nm, 2);         % signed along-track error (estimate - truth, North = course) at 60 / 120 s
C = NaN(nc, ns, nm);            % 1 if e <= k_chi sigma_r over the whole logged branch
Fsel = NaN(nc, ns);             % khgm: gust factor of the largest weight
Kd = NaN(nc, ns);               % kdall: drag scale at the loss / true
tag = cell(nc, 1);
for ic = 1:nc
    c = conds(ic);
    tag{ic} = sprintf('%s_v%d_%s_%s', c.wind, round(c.speed), c.model, c.yaw);
    for is = 1:ns
        f = fullfile(od, sprintf('envg_%s_%d.mat', tag{ic}, seeds(is)));
        if ~exist(f, 'file')
            continue;
        end
        Z = load(f);
        if ~isfield(Z.r, 'mis')
            continue;
        end
        e = Z.r.mis.S0(1).env;
        if isempty(e.t)
            continue;
        end
        td = Z.r.mis.S0(1).diverged - Z.r.t_loss;
        rn = [{'E0'}, Z.r.bank];
        for im = 1:nm
            j = find(strcmp(rn, names{im}), 1);
            v = e.e(j, :);
            [T(ic, is, im, :), D(ic, is, im, :)] = t_eps(e.t, e.d, v, epsm, H, td);
            E(ic, is, im, :) = e_at(e.t, v, tq, e_stop, td);
            for q = 1:2
                i = find(abs(e.t - tq(q)) < 1e-6, 1);
                if ~isempty(i)
                    A(ic, is, im, q) = e.ev(2*j - 1, i);
                end
            end
            ok = isfinite(v) & v <= e_stop;
            P = e.Pp(3*j - 2:3*j, ok);
            lmax = (P(1, :) + P(3, :))/2 + sqrt(((P(1, :) - P(3, :))/2).^2 + P(2, :).^2);
            C(ic, is, im) = all(v(ok) <= k_chi*sqrt(lmax));
        end
        [~, iw] = max(e.wgm);
        Fsel(ic, is) = fac(iw);
        j = find(strcmp(Z.r.bank, 'kdall'), 1);
        Kd(ic, is) = mean(e.kd(2*j + (1:2), 1))/mean(Z.r.params.kd_true);
    end
end
% paired HL ratios, per cell (rows 1..nc) and pooled (row nc + 1)
R.d50_kdall = ratio(pool(D(:, :, 4, 2)), pool(D(:, :, 2, 2)), Inf);
R.e300_kdall = ratio(pool(E(:, :, 4, 3)), pool(E(:, :, 2, 3)), e_stop);
R.d50_e0 = ratio(pool(D(:, :, 4, 2)), pool(D(:, :, 1, 2)), Inf);
R.e300_e0 = ratio(pool(E(:, :, 4, 3)), pool(E(:, :, 1, 3)), e_stop);
R.d50_k4_kdall = ratio(pool(D(:, :, 3, 2)), pool(D(:, :, 2, 2)), Inf);
R.e300_k4_kdall = ratio(pool(E(:, :, 3, 3)), pool(E(:, :, 2, 3)), e_stop);
R.d50_kdall_e0 = ratio(pool(D(:, :, 2, 2)), pool(D(:, :, 1, 2)), Inf);
rows = [tag; {'POOLED'}];
fprintf('ENV-G pilot (Octave, dev seeds %d-%d, replay, %d s branch)\n', seeds(1), seeds(end), H);
lab = {'d50_kdall', 'D50 khgm / kdall'; 'e300_kdall', 'deviation at 300 s khgm / kdall'; 'd50_e0', 'D50 khgm / E0'; ...
    'e300_e0', 'deviation at 300 s khgm / E0'; 'd50_k4_kdall', 'D50 khg4 / kdall'; 'e300_k4_kdall', ...
    'deviation at 300 s khg4 / kdall'; 'd50_kdall_e0', 'D50 kdall / E0'};
for il = 1:size(lab, 1)
    X = R.(lab{il, 1});
    fprintf('\n%s: HL [95 %% CI] (pairs)\n', lab{il, 2});
    for i = 1:numel(rows)
        fprintf('  %-22s %.2f [%.2f, %.2f]  (%d)\n', rows{i}, X.hl(i), X.lo(i), X.hi(i), X.n(i));
    end
end
fprintf('\nPer cell: median D50 [m] E0 / kdall / khg4 / khgm; median deviation 300 s; along-track error at 120 s;\n');
fprintf('coverage (e <= %.2f sigma over the branch); khgm selected gust factor (share); kdall scale / true\n', k_chi);
for ic = 1:nc
    fprintf(' %s\n', tag{ic});
    fprintf('   D50 %s | e300 %s | along120 %s | cov %s\n', fm(D(ic, :, :, 2)), fm(E(ic, :, :, 3)), fm(A(ic, :, :, 2)), ...
        strjoin(arrayfun(@(m) sprintf('%.2f', nmean(C(ic, :, m))), 1:nm, 'UniformOutput', false), ' / '));
    fprintf('   khgm selected:');
    for q = 1:numel(fac)
        fprintf(' x%g %.0f%%', fac(q), 100*mean(Fsel(ic, ~isnan(Fsel(ic, :))) == fac(q)));
    end
    fprintf('   kdall scale / true %.2f\n', nmedian(Kd(ic, :)));
end
cov = arrayfun(@(m) nmean(reshape(C(:, :, m), 1, [])), 1:nm);
fprintf('\npooled coverage E0 / kdall / khg4 / khgm: %.2f / %.2f / %.2f / %.2f\n', cov);
a = R.d50_kdall.hl(end) >= lim.d50_kdall && R.e300_kdall.hl(end) <= lim.e300_kdall;
b = R.d50_e0.hl(end) >= lim.d50_e0 && R.e300_e0.hl(end) <= lim.e300_e0;
go = (a || b) && cov(4) >= lim.cov;
verdict = 'NEGATIVE pilot';
if go
    verdict = 'GO to a closed-loop pilot';
end
fprintf(['DECISION: (a) vs kdall: D50 %.2f (>= %.2f), e300 %.2f (<= %.2f) -> %d; (b) vs E0: D50 %.2f (>= %.2f), ' ...
    'e300 %.2f (<= %.2f) -> %d; coverage %.2f (>= %.2f) -> %s\n'], R.d50_kdall.hl(end), lim.d50_kdall, ...
    R.e300_kdall.hl(end), lim.e300_kdall, a, R.d50_e0.hl(end), lim.d50_e0, R.e300_e0.hl(end), lim.e300_e0, b, ...
    cov(4), lim.cov, verdict);
S = struct('tag', {tag}, 'names', {names}, 'seeds', seeds, 'fac', fac, 'T', T, 'D', D, 'E', E, 'A', A, 'C', C, ...
    'Fsel', Fsel, 'Kd', Kd, 'R', R, 'cov', cov, 'go', go);
save(fullfile(od, 'envg_summary.mat'), 'S', '-v7');
end

function s = fm(X)
% medians over seeds of the members, 'a / b / c / d'
X = squeeze(X);
s = strjoin(arrayfun(@(m) sprintf('%.0f', nmedian(X(:, m))), 1:size(X, 2), 'UniformOutput', false), ' / ');
end

function Y = pool(X)
% rows 1..nc: the cells, NaN-padded; row nc + 1: all (cell, seed) pairs
[nc, ns] = size(X);
Y = NaN(nc + 1, nc*ns);
Y(1:nc, 1:ns) = X;
Y(nc + 1, :) = reshape(X, 1, []);
end

function R = ratio(X, Y, cap)
% paired HL ratio X / Y with 95 % CI per row; pairs capped in both left out
n = size(X, 1);
R = struct('hl', NaN(n, 1), 'lo', NaN(n, 1), 'hi', NaN(n, 1), 'n', zeros(n, 1));
for i = 1:n
    a = X(i, :);
    b = Y(i, :);
    k = ~isnan(a) & ~isnan(b) & a > 0 & b > 0 & ~(a >= cap & b >= cap);
    lr = log(a(k)./b(k));
    R.n(i) = sum(k);
    if sum(k) >= 5 && any(lr ~= 0)
        [~, ~, hl, ci] = wsr_hl(lr);
        R.hl(i) = exp(hl); R.lo(i) = exp(ci(1)); R.hi(i) = exp(ci(2));
    elseif sum(k) >= 5
        R.hl(i) = 1; R.lo(i) = 1; R.hi(i) = 1;
    end
end
end

function [T, D] = t_eps(t, d, e, epsm, H, td)
% as ENV1D_SUMMARY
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

function v = e_at(t, e, tq, e_stop, td)
% as ENV1D_SUMMARY
v = NaN(1, numel(tq));
for q = 1:numel(tq)
    j = find(abs(t - tq(q)) < 1e-6, 1);
    if isfinite(td) && tq(q) >= td
        v(q) = e_stop;
    elseif isempty(j)
        if ~isempty(e) && (isnan(e(end)) || e(end) > e_stop)
            v(q) = e_stop;
        end
    elseif isnan(e(j))
        v(q) = e_stop;
    else
        v(q) = min(e(j), e_stop);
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

function m = nmean(x)
x = x(~isnan(x));
m = NaN;
if ~isempty(x)
    m = mean(x);
end
end
