function S = env1c_summary(set)
%ENV1C_SUMMARY Stage ENV1c summary (analysis/staged/env/ENV1c_criteria.md) from results/env/<set>_*:
%   part A (kdgm, the learnt gust model, against kdall), part B (the safe-distance predictor) and the
%   pre-registered verdicts. Writes results/env/<set>_summary.mat and <set>_tables.md. set defaults
%   to 'env1c'.
if nargin < 1
    set = 'env1c';
end
root = add_project_paths();
addpath(fullfile(root, 'checks'));
od = fullfile(root, 'results', 'env');
[conds, bank, seeds, e_stop, comp, B] = env1c_cells();
nm = [{'E0'}, bank];
nr = numel(nm);
epsm = [25 50 100];             % [m] CHECK: ENV1c criteria
nc = numel(conds);
ns = numel(seeds);
ne = numel(epsm);
D = NaN(nc, ns, nr, ne);
Cn = false(nc, ns, nr, ne);
Ee = NaN(nc, ns, nr);
Kd = NaN(nc, ns, nr, 3);
tk = [60 300 600];              % [s] CHECK: drag-scale log times
Sc = NaN(nc, ns, nr);           % part B score: max over the branch of e(t) / sigma_r(t)
W = NaN(nc, ns, numel(comp));   % kdgm weights at detection
F = cell(nc, ns);               % per flight: d and sigma_r (rows) for the predicted safe distance
stat = zeros(nc, 3);
tag = cell(nc, 1);
for ic = 1:nc
    c = conds(ic);
    tag{ic} = sprintf('%s_v%d_%s_%s', c.wind, round(c.speed), c.model, c.yaw);
    for is = 1:ns
        f = fullfile(od, sprintf('%s_%s_%d.mat', set, tag{ic}, seeds(is)));
        if ~exist(f, 'file')
            stat(ic, 3) = stat(ic, 3) + 1;
            continue;
        end
        Z = load(f);
        if ~isfield(Z.r, 'mis')
            stat(ic, 2) = stat(ic, 2) + 1;
            continue;
        end
        stat(ic, 1) = stat(ic, 1) + 1;
        e = Z.r.mis.S0(1).env;
        m = env_metrics(e, epsm, 0, e_stop);
        D(ic, is, :, :) = reshape(m.D, [1 1 nr ne]);
        Cn(ic, is, :, :) = reshape(m.cens, [1 1 nr ne]);
        sr = NaN(nr, numel(e.t));
        for ir = 1:nr
            v = e.e(ir, :);
            v(isnan(v)) = e_stop;
            Ee(ic, is, ir) = min(v(end), e_stop);
            for j = 1:3
                q = find(abs(e.t - tk(j)) < 1e-6, 1);
                if ~isempty(q)
                    Kd(ic, is, ir, j) = mean(e.kd(2*ir - 1:2*ir, q));
                end
            end
            for j = 1:numel(e.t)
                Pp = e.Pp(3*ir - 2:3*ir, j);
                if all(isfinite(Pp))
                    sr(ir, j) = sqrt(max(eig([Pp(1), Pp(2); Pp(2), Pp(3)])));
                end
            end
            k = isfinite(e.e(ir, :)) & isfinite(sr(ir, :)) & sr(ir, :) > 0;
            if any(k)
                Sc(ic, is, ir) = max(e.e(ir, k)./sr(ir, k));
            end
        end
        F{ic, is} = struct('d', e.d, 'sr', sr);
        W(ic, is, :) = reshape(e.wgm, [1 1 numel(comp)]);
    end
end
% --- paired HL ratios (cell x pair x [D25 D50 D100 e_end]); nz = number of non-zero log ratios ------
pairs = {'kdgm', 'kdall'; 'kdgm', 'E0'; 'kdall', 'E0'; 'kd', 'E0'; 'kdgm', 'kd'};
for j = 2:numel(comp)                   % comp(1) is kdall, already paired with E0
    pairs(end + 1, :) = {comp(j).name, 'E0'}; %#ok<AGROW>
end
np = size(pairs, 1);
R = struct('hl', NaN(nc, np, ne + 1), 'lo', NaN(nc, np, ne + 1), 'hi', NaN(nc, np, ne + 1), ...
    'nz', zeros(nc, np, ne + 1));
for ip = 1:np
    ia = find(strcmp(nm, pairs{ip, 1}));
    ib = find(strcmp(nm, pairs{ip, 2}));
    for ic = 1:nc
        for q = 1:ne + 1
            if q <= ne
                a = D(ic, :, ia, q); b = D(ic, :, ib, q);
                k = ~isnan(a) & ~isnan(b) & a > 0 & b > 0 & ~(Cn(ic, :, ia, q) & Cn(ic, :, ib, q) & abs(a - b) < 1e-9);
            else
                a = Ee(ic, :, ia); b = Ee(ic, :, ib);
                k = ~isnan(a) & ~isnan(b) & a > 0 & b > 0 & ~(a >= e_stop & b >= e_stop);
            end
            lr = log(a(k)./b(k));
            R.nz(ic, ip, q) = sum(lr ~= 0);
            if sum(k) >= 5 && R.nz(ic, ip, q) >= 1
                [~, ~, hl, ci] = wsr_hl(lr);
                R.hl(ic, ip, q) = exp(hl); R.lo(ic, ip, q) = exp(ci(1)); R.hi(ic, ip, q) = exp(ci(2));
            elseif sum(k) >= 5
                R.hl(ic, ip, q) = 1; R.lo(ic, ip, q) = 1; R.hi(ic, ip, q) = 1;
            end
        end
    end
end
% --- part A verdict (pre-registered) ---------------------------------------------------------------
A = struct();
ip = 1;                                 % kdgm / kdall
hz = (R.hi(:, ip, 1) < 1 & R.nz(:, ip, 1) >= 10) | (R.hi(:, ip, 2) < 1 & R.nz(:, ip, 2) >= 10);
A.harm = sum(hz);                       % CHECK: significantly worse, with >= 10 differing seeds
A.harm_cells = tag(hz);
A.primary = nmedian(R.hl(:, ip, 2));    % median over cells of HL D50 kdgm / kdall
A.longrange = nmedian(R.hl(:, ip, 4));  % median over cells of HL e_end kdgm / kdall
A.pass = [A.harm == 0, A.primary >= 1.05, A.longrange <= 1.10];   % CHECK: A1, A2, A3
A.verdict = all(A.pass);
% selected gust model (MAP) per flight
[~, Wmap] = max(W, [], 3);
Wmap(all(isnan(W), 3)) = NaN;
% --- part B: the safe-distance predictor -----------------------------------------------------------
cal = ismember(seeds, B.cal);
eva = ismember(seeds, B.eva);
cls = cell(nc, 1);
for ic = 1:nc
    cls{ic} = wind_class(conds(ic));
end
ucls = unique(cls, 'stable');
Bp = struct('name', nm, 'raw_cov', NaN, 'k_pool', NaN, 'cov_pool', NaN, 'cov_cls_pool', NaN(1, numel(ucls)), ...
    'eff_pool', NaN(1, ne), 'k_bin', NaN(1, numel(comp)), 'cov_bin', NaN, 'cov_cls_bin', NaN(1, numel(ucls)), ...
    'eff_bin', NaN(1, ne));
for ir = 1:nr
    s = Sc(:, :, ir);
    v = ~isnan(s);
    Bp(ir).raw_cov = mean(s(v) <= B.k_chi);
    sc = s(:, cal);
    sc = sc(~isnan(sc));
    Bp(ir).k_pool = conformal_k(sc, B.alpha);
    Kp = Bp(ir).k_pool*ones(nc, ns);
    [Bp(ir).cov_pool, Bp(ir).cov_cls_pool, Bp(ir).eff_pool] = evaluate(Kp, s, eva, F, D, Cn, ir, epsm, cls, ucls);
    % per selected gust model (the drone's own information at detection), merged into the pooled
    % factor where the calibration bin has fewer than n_bin_min flights
    Kb = Kp;
    for j = 1:numel(comp)
        sb = s(:, cal);
        mb = Wmap(:, cal) == j & ~isnan(sb);
        if sum(mb(:)) >= B.n_bin_min
            Bp(ir).k_bin(j) = conformal_k(sb(mb), B.alpha);
            Kb(Wmap == j) = Bp(ir).k_bin(j);
        end
    end
    [Bp(ir).cov_bin, Bp(ir).cov_cls_bin, Bp(ir).eff_bin] = evaluate(Kb, s, eva, F, D, Cn, ir, epsm, cls, ucls);
end
im = find(strcmp(nm, 'kdgm'));
Bg = struct();
Bg.pass = [Bp(im).cov_bin >= 0.92, all(Bp(im).cov_cls_bin >= 0.85), Bp(im).eff_bin(2) >= 0.5];   % CHECK: B1-B3
Bg.verdict = all(Bg.pass);
S = struct('conds', {conds}, 'tag', {tag}, 'names', {nm}, 'eps', epsm, 'D', D, 'cens', Cn, 'Ee', Ee, ...
    'Kd', Kd, 'tk', tk, 'score', Sc, 'W', W, 'Wmap', Wmap, 'comp', comp, 'stat', stat, 'pairs', {pairs}, ...
    'R', R, 'A', A, 'B', B, 'Bp', Bp, 'Bg', Bg, 'cls', {cls}, 'ucls', {ucls}, 'seeds', seeds);
save(fullfile(od, [set '_summary.mat']), 'S', '-v7');
write_tables(S, fullfile(od, [set '_tables.md']));
fprintf('%s: %d flights present, %d infeasible, %d missing\n', set, sum(stat(:, 1)), sum(stat(:, 2)), sum(stat(:, 3)));
fprintf('A (kdgm vs kdall): harmful cells %d, primary (median HL D50) %.3f, long range (median HL e_end) %.3f -> %s\n', ...
    A.harm, A.primary, A.longrange, pf(A.verdict));
fprintf('B (kdgm predictor): coverage %.3f (per class min %.3f), median D50_hat / D50 %.2f -> %s\n', ...
    Bp(im).cov_bin, min(Bp(im).cov_cls_bin), Bp(im).eff_bin(2), pf(Bg.verdict));
end

function c = wind_class(cond)
if ~strcmp(cond.model, 'base')
    c = 'model';
elseif any(strcmp(cond.wind, {'light', 'moderate', 'strong'}))
    c = cond.wind;
else
    c = 'synthetic';
end
end

function k = conformal_k(s, alpha)
% split-conformal factor: the ceil((n + 1)(1 - alpha))-th smallest calibration score (Inf if n too small)
s = sort(s(:));
j = ceil((numel(s) + 1)*(1 - alpha));
k = Inf;
if j <= numel(s)
    k = s(j);
end
end

function [cov, cov_cls, eff] = evaluate(K, s, eva, F, D, Cn, ir, epsm, cls, ucls)
% coverage (score <= factor) on the evaluation seeds, pooled and per wind class; efficiency: median over
% flights of predicted / true safe distance (true distance > 0 and not censored for the predictor's
% member), per eps
ok = false(0, 1);
oc = cell(0, 1);
rr = cell(1, numel(epsm));
for ic = 1:size(s, 1)
    for is = find(eva)
        if isnan(s(ic, is)) || isempty(F{ic, is})
            continue;
        end
        ok(end + 1, 1) = s(ic, is) <= K(ic, is); %#ok<AGROW>
        oc{end + 1, 1} = cls{ic}; %#ok<AGROW>
        for q = 1:numel(epsm)
            Dt = D(ic, is, ir, q);
            if Dt > 0 && ~Cn(ic, is, ir, q)
                rr{q}(end + 1) = d_hat(F{ic, is}.d, F{ic, is}.sr(ir, :), K(ic, is), epsm(q))/Dt;
            end
        end
    end
end
cov = mean(ok);
cov_cls = NaN(1, numel(ucls));
for j = 1:numel(ucls)
    cov_cls(j) = mean(ok(strcmp(oc, ucls{j})));
end
eff = cellfun(@(x) nmedian(x), rr);
end

function Dh = d_hat(d, sr, k, ep)
% predicted safe distance: distance flown at the first sample where k sigma_r >= eps (linear
% interpolation from d = 0 at the loss, where sigma_r is taken as its first logged value); the last
% logged distance if never
v = k*sr;
d = [0, d];
v = [v(1), v];
j = find(v >= ep, 1);
if isempty(j)
    good = find(isfinite(v), 1, 'last');
    Dh = d(good);
elseif j == 1
    Dh = 0;
else
    Dh = d(j - 1) + (ep - v(j - 1))/(v(j) - v(j - 1))*(d(j) - d(j - 1));
end
end

function m = nmedian(x)
x = x(~isnan(x));
m = NaN;
if ~isempty(x)
    m = median(x);
end
end

function s = pf(b)
s = 'FAIL';
if b
    s = 'PASS';
end
end

function write_tables(S, f)
fid = fopen(f, 'w');
fprintf(fid, '# ENV1c tables (dev, seeds %d-%d, heading held; generated by env1c_summary)\n\n', S.seeds(1), S.seeds(end));
fprintf(fid, '**A (kdgm vs kdall): %s** (harmful cells %d; median HL D50 %.3f; median HL e_end %.3f)\n\n', ...
    pf(S.A.verdict), S.A.harm, S.A.primary, S.A.longrange);
im = find(strcmp(S.names, 'kdgm'));
fprintf(fid, '**B (kdgm predictor): %s** (coverage %.3f; per class min %.3f; median D50_hat / D50 %.2f)\n\n', ...
    pf(S.Bg.verdict), S.Bp(im).cov_bin, min(S.Bp(im).cov_cls_bin), S.Bp(im).eff_bin(2));
lab = {'D25', 'D50', 'D100', 'e_end'};
for q = 1:4
    fprintf(fid, '\n## HL ratio [95 %% CI], %s\n\n| cell | n |', lab{q});
    for ip = 1:size(S.pairs, 1)
        fprintf(fid, ' %s / %s |', S.pairs{ip, 1}, S.pairs{ip, 2});
    end
    fprintf(fid, '\n|---|---|%s\n', repmat('---|', 1, size(S.pairs, 1)));
    for ic = 1:numel(S.tag)
        fprintf(fid, '| %s | %d |', S.tag{ic}, S.stat(ic, 1));
        for ip = 1:size(S.pairs, 1)
            fprintf(fid, ' %.2f [%.2f, %.2f] |', S.R.hl(ic, ip, q), S.R.lo(ic, ip, q), S.R.hi(ic, ip, q));
        end
        fprintf(fid, '\n');
    end
end
fprintf(fid, '\n## Median D50 [m]\n\n| cell |%s\n|---|%s\n', sprintf(' %s |', S.names{:}), repmat('---|', 1, numel(S.names)));
for ic = 1:numel(S.tag)
    fprintf(fid, '| %s |', S.tag{ic});
    for ir = 1:numel(S.names)
        fprintf(fid, ' %.0f |', nmedian(S.D(ic, :, ir, 2)));
    end
    fprintf(fid, '\n');
end
fprintf(fid, '\n## kdgm: selected gust model at detection (share of flights) and drag scale (60 / 300 / 600 s)\n\n| cell |');
fprintf(fid, ' x%g |', S.comp.f);
fprintf(fid, ' kdgm k_d | kdall k_d |\n|---|%s---|---|\n', repmat('---|', 1, numel(S.comp)));
ia = find(strcmp(S.names, 'kdall'));
for ic = 1:numel(S.tag)
    fprintf(fid, '| %s |', S.tag{ic});
    w = S.Wmap(ic, :);
    w = w(~isnan(w));
    for j = 1:numel(S.comp)
        fprintf(fid, ' %.0f %% |', 100*mean(w == j));
    end
    for ir = [im ia]
        v = squeeze(S.Kd(ic, :, ir, :));
        fprintf(fid, ' %s |', strjoin(arrayfun(@(j) sprintf('%.2f', nmedian(v(:, j))), 1:3, 'UniformOutput', false), ' / '));
    end
    fprintf(fid, '\n');
end
fprintf(fid, '\n## B: safe-distance predictor (evaluation seeds %d-%d; factor from %d-%d)\n\n', ...
    S.B.eva(1), S.B.eva(end), S.B.cal(1), S.B.cal(end));
fprintf(fid, '| estimator | raw coverage (k %.2f) | pooled k | coverage | %s | eff D25 / D50 / D100 | per-model coverage | %s | eff D25 / D50 / D100 |\n', ...
    S.B.k_chi, strjoin(strcat('cov', {' '}, S.ucls'), ' | '), strjoin(strcat('cov', {' '}, S.ucls'), ' | '));
fprintf(fid, '|---|---|---|---|%s---|---|%s---|\n', repmat('---|', 1, numel(S.ucls)), repmat('---|', 1, numel(S.ucls)));
for ir = 1:numel(S.names)
    b = S.Bp(ir);
    fprintf(fid, '| %s | %.3f | %.2f | %.3f |%s %s | %.3f |%s %s |\n', S.names{ir}, b.raw_cov, b.k_pool, b.cov_pool, ...
        sprintf(' %.3f |', b.cov_cls_pool), sprintf('%.2f / %.2f / %.2f', b.eff_pool), b.cov_bin, ...
        sprintf(' %.3f |', b.cov_cls_bin), sprintf('%.2f / %.2f / %.2f', b.eff_bin));
end
fclose(fid);
end
