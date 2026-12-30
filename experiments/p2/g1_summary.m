function S = g1_summary(od)
%G1_SUMMARY Stage G1 (analysis/staged/env/G1_criteria.md): horizontal gust intensity from the GNSS
%   phase with the GNSS velocity as the reference (G1_STAT), every case of G1_CELLS at once; the TI-2
%   statistic (E0's velocity as the reference) on the same flights as a reference column.
%   s_true = sqrt((var w_N + var w_E) / 2), w = truth wind (rows 18:19; evaluation only).
%   Per cell (wind, speed, model): PASS if
%     median s_true >= s_lo:  median of s_hat / s_true in [lo, hi]
%     median s_true <  s_lo:  median of |s_hat - s_true| <= e_abs
%   over the flights that did not abstain; NOT MEASURABLE if >= ab_max of the flown flights abstained.
%   Decision PASS(G1): no core cell FAIL / MISSING / NO READING and at most nm_max of the flown core
%   cells NOT MEASURABLE; ROBUST if, in addition, no robust cell FAILs.
if nargin < 1 || isempty(od)
    od = fullfile('results', 'env');
end
set = 'g1';
root = add_project_paths();
addpath(fullfile(root, 'experiments', 'wpr'));
addpath(fullfile(root, 'experiments', 'wpn'));
p = params_default();
w = wpr_params(p);
[conds, seeds, ~, ~, win, core, robust] = g1_cells();
an = p.drag.D2(2, 2)/p.drag.D2(1, 1);               % [-] SOURCE: CB Sec. IV-B, D2_yy / D2_xx
V_ab = p.wind.V_min;                % [m/s] SOURCE: params_default V_min (2 m/s): abstain below
lo = 0.77;                          % [-] CHECK: ratio band (+/- 30 %, as TI-1)
hi = 1.30;                          % [-] CHECK
s_lo = 0.3;                         % [m/s] CHECK: below this true intensity the absolute rule applies
e_abs = 0.1;                        % [m/s] CHECK: absolute error allowed below s_lo
ab_max = 0.5;                       % [-] CHECK: cell NOT MEASURABLE if this share of flights abstained
nm_max = 0.2;                       % [-] CHECK: FEASIBLE allows at most this share of core cells NOT MEASURABLE
g = struct('an', an, 'V_min', V_ab, 'h', 0.5/p.gnss.rate, 'n_min', 50);   % h SOURCE: half the GNSS interval (5 Hz, CB); n_min CHECK: 10 s of fixes
t0w = w.t_straight + w.T_ramp + win(1);
nc = numel(conds);
ns = numel(seeds);
Sh = NaN(nc, ns);
St = NaN(nc, ns);
S1 = NaN(nc, ns);
Ab = false(nc, ns);
Fl = false(nc, ns);
In = false(nc, ns);                 % infeasible for the mission (file present, not flown)
Mi = false(nc, ns);                 % file missing
nmiss = 0;
ninf = 0;
ndiv = 0;
tags = cell(1, nc);
for ic = 1:nc
    c = conds(ic);
    tags{ic} = sprintf('%s_v%d_%s', c.wind, round(c.speed), c.model);
    tag = sprintf('%s_v%d_%s_%s', c.wind, round(c.speed), c.model, c.yaw);
    for is = 1:ns
        f = fullfile(od, sprintf('%s_%s_cl%s_%d.mat', set, tag, c.main, seeds(is)));
        if ~exist(f, 'file')
            nmiss = nmiss + 1;
            Mi(ic, is) = true;
            continue;
        end
        Z = load(f);
        if ~isfield(Z.r, 'mis')
            ninf = ninf + 1;        % infeasible flight (as ENV: not flown)
            In(ic, is) = true;
            continue;
        end
        S0 = Z.r.mis.S0(1);
        if isfinite(S0.diverged) && S0.diverged < Z.r.t_loss
            ndiv = ndiv + 1;
            continue;
        end
        tr = S0.env.tr;
        k = tr(1, :) >= t0w & tr(1, :) < Z.r.t_loss;
        if sum(k) < 100
            continue;
        end
        Fl(ic, is) = true;
        t = tr(1, k);
        wt = [detr(t, tr(18, k)); detr(t, tr(19, k))];
        St(ic, is) = sqrt((var(wt(1, :)) + var(wt(2, :)))/2);
        [sh, ab] = g1_stat(tr, k, g);
        if ab
            Ab(ic, is) = true;
            continue;
        end
        Sh(ic, is) = sh;
        F = tr(14:15, k) - tr(16:17, k);         % TI-2 statistic on the same flight (reference only)
        V = mean(tr(2:3, k), 2);
        nV = norm(V);
        fm = mean(F, 2);
        mx = -fm(1)/(nV*V(1));
        M = diag([mx, mx*an]);
        J = nV*eye(2) + V*V.'/nV;
        Fp = [detr(t, F(1, :)); detr(t, F(2, :))];
        va = -(J\(M\Fp));
        vg = [detr(t, tr(6, k)); detr(t, tr(7, k))];
        gt = vg - va;
        n2 = [var(diff(F(1, :))), var(diff(F(2, :)))]/2;
        Ji = J\eye(2);
        Cn = Ji*(M\diag(n2)/M)*Ji.';
        S1(ic, is) = sqrt(max((var(gt(1, :)) + var(gt(2, :)) - trace(Cn))/2, 0));
    end
end
fprintf('G1: horizontal gust intensity, GNSS velocity as the reference, white noise by autocovariance extrapolation\n');
fprintf('(E0 flying, dev seeds %d-%d) missing %d; infeasible %d; diverged before the loss %d\n\n', ...
    seeds(1), seeds(end), nmiss, ninf, ndiv);
fprintf('%-22s %5s %5s | %-17s | %-21s | %-13s | %s\n', 'cell', 'flown', 'abst', 's_hat / s_true', ...
    'ratio med [IQR]', '|err| med', 'verdict  (TI-2 ratio, same flights)');
V = cell(1, nc);
for ic = 1:nc
    ok = Fl(ic, :) & ~Ab(ic, :);
    nf = sum(Fl(ic, :));
    na = sum(Ab(ic, :));
    r = Sh(ic, ok)./St(ic, ok);
    e = abs(Sh(ic, ok) - St(ic, ok));
    mt = nmedian(St(ic, Fl(ic, :)));
    if any(Mi(ic, :))
        V{ic} = 'MISSING';              % incomplete run: counted as FAIL
    elseif nf == 0 && all(In(ic, :))
        V{ic} = 'NOT FLOWN';             % every flight infeasible for the mission (as ENV): no reading
    elseif nf == 0
        V{ic} = 'NO READING';           % flights present but none usable (diverged / short window): FAIL
    elseif na >= ab_max*nf
        V{ic} = 'NOT MEASURABLE';
    elseif mt >= s_lo
        V{ic} = pf(nmedian(r) >= lo && nmedian(r) <= hi);
    else
        V{ic} = pf(nmedian(e) <= e_abs);
    end
    fprintf('%-22s %5d %5d | %6.3f / %6.3f  | %5.2f [%5.2f, %5.2f]   | %6.3f        | %s  (%.2f)\n', tags{ic}, nf, na, ...
        nmedian(Sh(ic, ok)), mt, nmedian(r), q(r, 0.25), q(r, 0.75), nmedian(e), V{ic}, ...
        nmedian(S1(ic, ok)./St(ic, ok)));
end
fc = V(core);
fr = V(robust);
fail_c = tags(core(strcmp(fc, 'FAIL') | strcmp(fc, 'MISSING') | strcmp(fc, 'NO READING')));
nm_c = tags(core(strcmp(fc, 'NOT MEASURABLE')));
fail_r = tags(robust(strcmp(fr, 'FAIL') | strcmp(fr, 'MISSING') | strcmp(fr, 'NO READING')));
nm_r = tags(robust(strcmp(fr, 'NOT MEASURABLE')));
fprintf('\ncore: %d cells; PASS %d, FAIL %d, NOT MEASURABLE %d\n', numel(core), sum(strcmp(fc, 'PASS')), ...
    numel(fail_c), numel(nm_c));
fprintf('robust: %d cells; PASS %d, FAIL %d, NOT MEASURABLE %d\n', numel(robust), sum(strcmp(fr, 'PASS')), ...
    numel(fail_r), numel(nm_r));
fprintf('FAIL (core): %s\nNOT MEASURABLE (core): %s\nFAIL (robust): %s\nNOT MEASURABLE (robust): %s\n', ...
    strjoin(fail_c, ', '), strjoin(nm_c, ', '), strjoin(fail_r, ', '), strjoin(nm_r, ', '));
fprintf('NOT FLOWN (all flights infeasible): %s\n', strjoin(tags(strcmp(V, 'NOT FLOWN')), ', '));
nfl = sum(~strcmp(fc, 'NOT FLOWN'));
if nfl > 0 && isempty(fail_c) && numel(nm_c) <= nm_max*nfl
    v = 'PASS';
    if isempty(fail_r)
        v = 'PASS and ROBUST';
    end
else
    v = 'FAIL';
end
fprintf('DECISION G1: %s\n', v);
S = struct('tags', {tags}, 'Sh', Sh, 'St', St, 'S_ti2', S1, 'Ab', Ab, 'Fl', Fl, 'verdict', {V}, 'decision', v);
end

function y = detr(t, x)
% Remove the least-squares line (row out).
A = [ones(numel(t), 1), (t(:) - mean(t))];
y = (x(:) - A*(A\x(:))).';
end

function m = nmedian(x)
x = x(isfinite(x));
if isempty(x)
    m = NaN;
else
    m = median(x);
end
end

function v = q(x, a)
x = sort(x(isfinite(x)));
if isempty(x)
    v = NaN;
else
    v = x(max(1, min(numel(x), round(a*(numel(x) - 1)) + 1)));
end
end

function s = pf(ok)
if ok
    s = 'PASS';
else
    s = 'FAIL';
end
end
