function S = env1d_summary(set)
%ENV1D_SUMMARY Stage ENV1d summary (analysis/staged/env/ENV1d_criteria.md): closed-loop flights
%   results/env/<set>_*_cl<main>_<seed>.mat against the replay flights of ENV1c (E0, kd, kdall) and
%   ENV1b (cons15) of the same seeds (results/env/env1c_*, env1b_*; NaN where absent). Prints the three
%   pre-registered verdicts; writes results/env/<set>_summary.mat and <set>_tables.md.
if nargin < 1
    set = 'env1d';
end
root = add_project_paths();
addpath(fullfile(root, 'checks'));
od = fullfile(root, 'results', 'env');
[~, seeds, e_stop, cells, mains] = env1d_cells();
H = 600;                        % [s] branch length (ENV_RUN horizon)
epsm = [25 50 100];             % [m] CHECK: ENV1d criteria
tq = [60 120 300 600];          % [s] CHECK: error log times
nc = numel(cells);
ns = numel(seeds);
nm = numel(mains);
ne = numel(epsm);
names = {mains.name};
Tf = NaN(nc, ns, nm, ne);       % flying: time to the first deviation above eps
Df = NaN(nc, ns, nm, ne);       % flying: true ground distance at that time
Ef = NaN(nc, ns, nm, numel(tq));% flying: deviation at tq (e_stop where the estimator stopped beyond it)
Dg = NaN(nc, ns, nm);           % true ground distance at the branch end
Tr = NaN(nc, ns, nm, ne);       % replay (truth controller), same seed
Er = NaN(nc, ns, nm, numel(tq));
Tp = NaN(nc, ns, nm, ne);       % passive on the E0-flown flight (kdall, kd, cons15)
Tq = NaN(nc, ns, nm, ne);       % passive E0 on the flight flown by the main (kdall, kd, cons15)
stat = zeros(nc, nm, 3);        % flown / infeasible / missing
short = zeros(nc, nm);          % branches that ended early with no estimator beyond e_stop
div = zeros(nc, nm, 2);         % diverged flights (non-finite state or ground speed > 50 m/s): before / after the loss
tag = cell(nc, 1);
for ic = 1:nc
    c = cells(ic);
    tag{ic} = sprintf('%s_v%d_%s_Y0', c.wind, round(c.speed), c.model);
    for is = 1:ns
        for im = 1:nm
            f = fullfile(od, sprintf('%s_%s_cl%s_%d.mat', set, tag{ic}, names{im}, seeds(is)));
            if ~exist(f, 'file')
                stat(ic, im, 3) = stat(ic, im, 3) + 1;
                continue;
            end
            Z = load(f);
            if ~isfield(Z.r, 'mis')
                stat(ic, im, 2) = stat(ic, im, 2) + 1;
                continue;
            end
            stat(ic, im, 1) = stat(ic, im, 1) + 1;
            e = Z.r.mis.S0(1).env;
            td = Z.r.mis.S0(1).diverged - Z.r.t_loss;   % [s] after the loss; NaN if not diverged
            if isfinite(td)
                div(ic, im, 1 + (td >= 0)) = div(ic, im, 1 + (td >= 0)) + 1;
            end
            [Tf(ic, is, im, :), Df(ic, is, im, :)] = t_eps(e.t, e.d, e.e(1, :), epsm, H, td);
            Ef(ic, is, im, :) = e_at(e.t, e.e(1, :), tq, e_stop, td);
            Dg(ic, is, im) = 0;
            if ~isempty(e.d)
                Dg(ic, is, im) = e.d(end);
            end
            if ~isfinite(td) && (isempty(e.t) || e.t(end) < H - 1) && ~(max([e.e(1, :), 0]) > e_stop)
                short(ic, im) = short(ic, im) + 1;
            end
            bk = Z.r.bank;
            for j = 1:numel(bk)
                tj = t_eps(e.t, e.d, e.e(j + 1, :), epsm, H, td);
                if im == 1
                    Tp(ic, is, strcmp(names, bk{j}), :) = tj;   % kd / kdall / cons15 passive on E0's flight
                else
                    Tq(ic, is, im, :) = tj;                     % E0 ('std' / 'stdp') passive on the main's flight
                end
            end
        end
        % replay flights of the same seed: ENV1c (E0, kd, kdall), ENV1b (cons15)
        f = fullfile(od, sprintf('env1c_%s_%d.mat', tag{ic}, seeds(is)));
        if exist(f, 'file')
            Z = load(f);
            if isfield(Z.r, 'mis')
                e = Z.r.mis.S0(1).env;
                td = Z.r.mis.S0(1).diverged - Z.r.t_loss;
                rn = [{'std'}, Z.r.bank];
                for im = 1:nm
                    j = find(strcmp(rn, names{im}), 1);
                    if ~isempty(j)
                        Tr(ic, is, im, :) = t_eps(e.t, e.d, e.e(j, :), epsm, H, td);
                        Er(ic, is, im, :) = e_at(e.t, e.e(j, :), tq, e_stop, td);
                    end
                end
            end
        end
        f = fullfile(od, sprintf('env1b_%s_%d.mat', tag{ic}, seeds(is)));
        if exist(f, 'file')
            Z = load(f);
            if isfield(Z.r, 'mis')
                e = Z.r.mis.S0(1).env;
                td = Z.r.mis.S0(1).diverged - Z.r.t_loss;
                rn = [{'std'}, Z.r.bank];
                j = find(strcmp(rn, 'cons15'), 1);
                im = find(strcmp(names, 'cons15'));
                if ~isempty(j)
                    Tr(ic, is, im, :) = t_eps(e.t, e.d, e.e(j, :), epsm, H, td);
                    Er(ic, is, im, :) = e_at(e.t, e.e(j, :), tq, e_stop, td);
                end
            end
        end
    end
end
% --- paired HL ratios per cell --------------------------------------------------------------------
A = ratio(Tf, Tr, H);                           % flying / replay, per main (cell x main x eps)
R = ratio(Tf, repmat(Tf(:, :, 1, :), [1 1 nm 1]), H);       % flying / E0 flying
Ro = ratio(Tr, repmat(Tr(:, :, 1, :), [1 1 nm 1]), H);      % replay / E0 replay
P = ratio(Tp, Tf, H);                           % passive on E0's flight / flying
Q = ratio(Tq, repmat(Tf(:, :, 1, :), [1 1 nm 1]), H);       % E0 passive on the main's flight / E0 flying
Re = ratio(Ef, repmat(Ef(:, :, 1, :), [1 1 nm 1]), e_stop); % deviation at tq: flying / E0 flying
% --- pre-registered verdicts ------------------------------------------------------------------------
V = struct('name', names, 'bias_med', NaN, 'bias_cells', 0, 'bias_n', 0, 'bias', '', 'rank_med', NaN, ...
    'rank_better', 0, 'rank_worse', 0, 'e600_med', NaN, 'proxy_med', NaN, 'proxy', '');
for im = 1:nm
    a = A.hl(:, im, 2);
    V(im).bias_med = nmedian(a);
    V(im).bias_n = sum(~isnan(a));
    V(im).bias_cells = sum(A.hi(:, im, 2) < 1);
    if V(im).bias_med <= 0.8 && V(im).bias_cells >= V(im).bias_n/2
        V(im).bias = 'BIASED';          % CHECK: V1
    elseif V(im).bias_med >= 0.9 && V(im).bias_med <= 1.1
        V(im).bias = 'unbiased';
    else
        V(im).bias = 'inconclusive';
    end
    if im > 1
        V(im).rank_med = nmedian(R.hl(:, im, 2));
        V(im).rank_better = sum(R.lo(:, im, 2) > 1);
        V(im).rank_worse = sum(R.hi(:, im, 2) < 1);
        V(im).e600_med = nmedian(Re.hl(:, im, 4));
        V(im).proxy_med = nmedian(P.hl(:, im, 2));
        if V(im).proxy_med >= 0.9 && V(im).proxy_med <= 1.1
            V(im).proxy = 'valid';      % CHECK: V3
        else
            V(im).proxy = 'not valid';
        end
    end
end
S = struct('cells', cells, 'tag', {tag}, 'names', {names}, 'eps', epsm, 'tq', tq, 'seeds', seeds, 'Tf', Tf, ...
    'Df', Df, 'Ef', Ef, 'Dg', Dg, 'Tr', Tr, 'Er', Er, 'Tp', Tp, 'Tq', Tq, 'stat', stat, 'short', short, 'div', div, ...
    'A', A, 'R', R, 'Ro', Ro, 'P', P, 'Q', Q, 'Re', Re, 'V', V);
S = S(1);
save(fullfile(od, [set '_summary.mat']), 'S', '-v7');
write_tables(S, fullfile(od, [set '_tables.md']));
fprintf('%s: %d flights flown, %d infeasible, %d missing; %d short branches\n', set, sum(sum(stat(:, :, 1))), ...
    sum(sum(stat(:, :, 2))), sum(sum(stat(:, :, 3))), sum(short(:)));
for im = 1:nm
    fprintf('diverged flights, %-7s flying: %d before the loss, %d after\n', names{im}, sum(sum(div(:, im, 1))), ...
        sum(sum(div(:, im, 2))));
end
for im = 1:nm
    fprintf('V1 replay bias %-7s median HL T50 flying / replay %.2f, CI < 1 in %d of %d cells -> %s\n', names{im}, ...
        V(im).bias_med, V(im).bias_cells, V(im).bias_n, V(im).bias);
end
for im = 2:nm
    fprintf('V2 closed loop %-7s vs E0: median HL T50 %.2f (better in %d, worse in %d of %d cells); median HL e600 %.2f\n', ...
        names{im}, V(im).rank_med, V(im).rank_better, V(im).rank_worse, nc, V(im).e600_med);
end
for im = 2:nm
    fprintf('V3 passive proxy %-7s median HL T50 passive / flying %.2f -> %s\n', names{im}, V(im).proxy_med, V(im).proxy);
end
end

function [T, D] = t_eps(t, d, e, epsm, H, td)
% time after the loss (and true ground distance) at the first logged deviation above eps, linear
% interpolation from e = 0 at the loss; censored at H (D: the last logged distance) if never. A diverged
% flight (td: divergence time after the loss, NaN if none) counts as beyond every eps from max(td, 0) on.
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
% deviation at tq; e_stop once the estimator stopped beyond it, the branch ended (all beyond it) or the
% flight diverged (td: divergence time after the loss, NaN if none)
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

function R = ratio(X, Y, cap)
% paired HL ratio X / Y with 95 % CI per (cell, main, column); pairs censored / capped in both are left
% out; nz = pairs with a non-zero log ratio (Wilcoxon drops zeros)
sz = [size(X, 1), size(X, 3), size(X, 4)];
R = struct('hl', NaN(sz), 'lo', NaN(sz), 'hi', NaN(sz), 'n', zeros(sz), 'nz', zeros(sz));
for ic = 1:sz(1)
    for im = 1:sz(2)
        for q = 1:sz(3)
            a = X(ic, :, im, q);
            b = Y(ic, :, im, q);
            k = ~isnan(a) & ~isnan(b) & a > 0 & b > 0 & ~(a >= cap & b >= cap);
            lr = log(a(k)./b(k));
            R.n(ic, im, q) = sum(k);
            R.nz(ic, im, q) = sum(lr ~= 0);
            if sum(k) >= 5 && R.nz(ic, im, q) >= 1
                [~, ~, hl, ci] = wsr_hl(lr);
                R.hl(ic, im, q) = exp(hl); R.lo(ic, im, q) = exp(ci(1)); R.hi(ic, im, q) = exp(ci(2));
            elseif sum(k) >= 5
                R.hl(ic, im, q) = 1; R.lo(ic, im, q) = 1; R.hi(ic, im, q) = 1;
            end
        end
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

function write_tables(S, f)
fid = fopen(f, 'w');
nm = numel(S.names);
fprintf(fid, '# ENV1d tables (closed loop, dev seeds %d-%d, heading held; generated by env1d_summary)\n\n', S.seeds(1), S.seeds(end));
fprintf(fid, 'Diverged flights (flying estimator: before / after the loss):');
for im = 1:nm
    fprintf(fid, ' %s %d / %d;', S.names{im}, sum(sum(S.div(:, im, 1))), sum(sum(S.div(:, im, 2))));
end
fprintf(fid, '\n\n');
fprintf(fid, '| estimator | V1: median HL T50 flying / replay | cells with CI < 1 | verdict | V2: median HL T50 vs E0 (flying) | better / worse cells | median HL e600 vs E0 | V3: median HL T50 passive / flying | proxy |\n|---|---|---|---|---|---|---|---|---|\n');
for im = 1:nm
    v = S.V(im);
    fprintf(fid, '| %s | %.2f | %d of %d | %s | %.2f | %d / %d | %.2f | %.2f | %s |\n', v.name, v.bias_med, v.bias_cells, ...
        v.bias_n, v.bias, v.rank_med, v.rank_better, v.rank_worse, v.e600_med, v.proxy_med, v.proxy);
end
fprintf(fid, '\n## Median T50 [s] and true ground distance at T50 [m], flying (closed loop) and replay\n\n| cell | n |');
fprintf(fid, ' %s fly |', S.names{:});
fprintf(fid, ' %s replay |', S.names{:});
fprintf(fid, ' %s D50 fly |', S.names{:});
fprintf(fid, '\n|---|---|%s\n', repmat('---|', 1, 3*nm));
for ic = 1:numel(S.tag)
    fprintf(fid, '| %s | %d |', S.tag{ic}, S.stat(ic, 1, 1));
    for im = 1:nm
        fprintf(fid, ' %.0f |', nmedian(S.Tf(ic, :, im, 2)));
    end
    for im = 1:nm
        fprintf(fid, ' %.0f |', nmedian(S.Tr(ic, :, im, 2)));
    end
    for im = 1:nm
        fprintf(fid, ' %.0f |', nmedian(S.Df(ic, :, im, 2)));
    end
    fprintf(fid, '\n');
end
tabs = {'A', 'T50 flying / replay (same estimator)', 2; 'R', 'T50 flying / E0 flying', 2; ...
    'Ro', 'T50 replay / E0 replay', 2; 'R', 'T25 flying / E0 flying', 1; 'R', 'T100 flying / E0 flying', 3; ...
    'Re', 'deviation at 300 s, flying / E0 flying', 3; 'Re', 'deviation at 600 s, flying / E0 flying', 4; ...
    'P', 'T50 passive on the E0-flown flight / flying', 2; 'Q', 'T50 E0 passive on the estimator''s flight / E0 flying', 2};
for it = 1:size(tabs, 1)
    X = S.(tabs{it, 1});
    q = tabs{it, 3};
    fprintf(fid, '\n## HL ratio [95 %% CI]: %s\n\n| cell |', tabs{it, 2});
    fprintf(fid, ' %s |', S.names{:});
    fprintf(fid, '\n|---|%s\n', repmat('---|', 1, nm));
    for ic = 1:numel(S.tag)
        fprintf(fid, '| %s |', S.tag{ic});
        for im = 1:nm
            fprintf(fid, ' %.2f [%.2f, %.2f] |', X.hl(ic, im, q), X.lo(ic, im, q), X.hi(ic, im, q));
        end
        fprintf(fid, '\n');
    end
end
fprintf(fid, '\n## Median deviation [m] at 60 / 120 / 300 / 600 s, flying; true ground distance at the branch end [m]\n\n| cell |');
fprintf(fid, ' %s |', S.names{:});
fprintf(fid, ' %s dist |', S.names{:});
fprintf(fid, '\n|---|%s\n', repmat('---|', 1, 2*nm));
for ic = 1:numel(S.tag)
    fprintf(fid, '| %s |', S.tag{ic});
    for im = 1:nm
        v = squeeze(S.Ef(ic, :, im, :));
        fprintf(fid, ' %s |', strjoin(arrayfun(@(j) sprintf('%.0f', nmedian(v(:, j))), 1:size(v, 2), 'UniformOutput', false), ' / '));
    end
    for im = 1:nm
        fprintf(fid, ' %.0f |', nmedian(S.Dg(ic, :, im)));
    end
    fprintf(fid, '\n');
end
fclose(fid);
end
