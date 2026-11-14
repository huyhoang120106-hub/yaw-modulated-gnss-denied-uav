function S = g1c_summary(od)
%G1C_SUMMARY Stage G1c (analysis/staged/env/G1c_criteria.md): the gust intensity of E1g (lag-1 statistic,
%   E1g FLYING the vehicle; same rule as G1b) at the loss (its own online value, log row 30; abstention flag row 31), every cell of
%   E1A_CELLS, with the G1 rule. References on the same flights (not part of the decision): the G1
%   statistic with E0's air velocity (G1_STAT), and the error of the mean air velocity along body x of
%   E1g (log rows 23) and of E0 (rows 2) against the truth (rows 10; evaluation only).
%   s_true = sqrt((var w_N + var w_E) / 2), w = truth wind (rows 18:19; evaluation only).
%   Per cell: PASS if  median s_true >= s_lo: median s_hat / s_true in [lo, hi];
%                      median s_true <  s_lo: median |s_hat - s_true| <= e_abs;
%   NOT MEASURABLE if >= ab_max of the flown flights abstained. Decision PASS(G1b): no core cell FAIL /
%   MISSING / NO READING and at most nm_max of the flown core cells NOT MEASURABLE; ROBUST if, in
%   addition, no robust cell FAILs.
if nargin < 1 || isempty(od)
    od = fullfile('results', 'env');
end
root = add_project_paths();
addpath(fullfile(root, 'experiments', 'wpr'));
addpath(fullfile(root, 'experiments', 'wpn'));
p = params_default();
w = wpr_params(p);
[conds, seeds, ~, ~, win, core, robust] = g1c_cells();
an = p.drag.D2(2, 2)/p.drag.D2(1, 1);   % [-] SOURCE: CB Sec. IV-B, D2_yy / D2_xx (as G1)
V_ab = p.wind.V_min;                % [m/s] SOURCE: params_default V_min (as G1)
lo = 0.77;                          % [-] CHECK: G1 ratio band
hi = 1.30;                          % [-] CHECK
s_lo = 0.3;                         % [m/s] CHECK: absolute rule below
e_abs = 0.1;                        % [m/s] CHECK
ab_max = 0.5;                       % [-] CHECK: NOT MEASURABLE share
nm_max = 0.2;                       % [-] CHECK: share of core cells allowed NOT MEASURABLE
g = struct('an', an, 'V_min', V_ab, 'h', 0.5/p.gnss.rate, 'n_min', 50);   % as G1_SUMMARY
t0w = w.t_straight + w.T_ramp + win(1);
nc = numel(conds);
ns = numel(seeds);
Sh = NaN(nc, ns);
St = NaN(nc, ns);
S0 = NaN(nc, ns);
dV = NaN(nc, ns, 2);
Ab = false(nc, ns);
Fl = false(nc, ns);
In = false(nc, ns);
Mi = false(nc, ns);
cnt = struct('miss', 0, 'inf', 0, 'div', 0);
tags = cell(1, nc);
for ic = 1:nc
    c = conds(ic);
    tags{ic} = sprintf('%s_v%d_%s', c.wind, round(c.speed), c.model);   % model may combine ('sh08+vp085')
    for is = 1:ns
        f = fullfile(od, sprintf('g1c_%s_v%d_%s_%s_cl%s_%d.mat', c.wind, round(c.speed), c.model, c.yaw, ...
            c.main, seeds(is)));
        if ~exist(f, 'file')
            cnt.miss = cnt.miss + 1;
            Mi(ic, is) = true;
            continue;
        end
        Z = load(f);
        if ~isfield(Z.r, 'mis')
            cnt.inf = cnt.inf + 1;
            In(ic, is) = true;
            continue;
        end
        Sx = Z.r.mis.S0(1);
        if isfinite(Sx.diverged) && Sx.diverged < Z.r.t_loss
            cnt.div = cnt.div + 1;
            continue;
        end
        tr = Sx.env.tr;
        k = tr(1, :) >= t0w & tr(1, :) < Z.r.t_loss;
        if sum(k) < 100
            continue;
        end
        Fl(ic, is) = true;
        t = tr(1, k);
        St(ic, is) = sqrt((var(dtr(t, tr(18, k))) + var(dtr(t, tr(19, k))))/2);
        e = tr(23:33, end);
        if e(9) > 0
            Ab(ic, is) = true;
        else
            Sh(ic, is) = e(8);
        end
        S0(ic, is) = g1_stat(tr, k, g);
        vt = mean(tr(10, k));
        dV(ic, is, :) = [abs(mean(tr(23, k)) - vt), abs(mean(tr(2, k)) - vt)];
    end
end
fprintf('G1c: gust intensity of E1g at the loss (lag-1 statistic; E1g flying, E0 passive), dev seeds %d-%d\n', ...
    seeds(1), seeds(end));
fprintf('missing %d; infeasible %d; diverged before the loss %d\n\n', cnt.miss, cnt.inf, cnt.div);
fprintf('%-20s %5s %5s | %-17s | %-21s | %-8s | %-14s | %s\n', 'cell', 'flown', 'abst', 's_hat / s_true', ...
    'ratio med [IQR]', '|err| med', 'verdict', 'ref: G1 ratio (E0 V, passive); med |V_x err| E1g / E0');
V = cell(1, nc);
for ic = 1:nc
    ok = Fl(ic, :) & ~Ab(ic, :);
    nf = sum(Fl(ic, :));
    na = sum(Ab(ic, :));
    r = Sh(ic, ok)./St(ic, ok);
    er = abs(Sh(ic, ok) - St(ic, ok));
    mt = nmedian(St(ic, Fl(ic, :)));
    if any(Mi(ic, :))
        V{ic} = 'MISSING';
    elseif nf == 0 && any(In(ic, :))
        V{ic} = 'NOT FLOWN';
    elseif nf == 0
        V{ic} = 'NO READING';
    elseif na >= ab_max*nf
        V{ic} = 'NOT MEASURABLE';
    elseif mt >= s_lo
        V{ic} = pf(nmedian(r) >= lo && nmedian(r) <= hi);
    else
        V{ic} = pf(nmedian(er) <= e_abs);
    end
    fl = Fl(ic, :);
    fprintf('%-20s %5d %5d | %6.3f / %6.3f  | %5.2f [%5.2f, %5.2f]   | %6.3f   | %-14s | %5.2f; %5.2f / %5.2f\n', ...
        tags{ic}, nf, na, nmedian(Sh(ic, ok)), mt, nmedian(r), q(r, 0.25), q(r, 0.75), nmedian(er), V{ic}, ...
        nmedian(S0(ic, fl)./St(ic, fl)), nmedian(dV(ic, fl, 1)), nmedian(dV(ic, fl, 2)));
end
bad = @(v) strcmp(v, 'FAIL') | strcmp(v, 'MISSING') | strcmp(v, 'NO READING');
fc = V(core);
fr = V(robust);
fail_c = tags(core(bad(fc)));
nm_c = tags(core(strcmp(fc, 'NOT MEASURABLE')));
fail_r = tags(robust(bad(fr)));
fprintf('\ncore: %d cells; PASS %d, FAIL %d, NOT MEASURABLE %d\n', numel(core), sum(strcmp(fc, 'PASS')), ...
    numel(fail_c), numel(nm_c));
fprintf('robust: %d cells; PASS %d, FAIL %d, NOT MEASURABLE %d\n', numel(robust), sum(strcmp(fr, 'PASS')), ...
    numel(fail_r), sum(strcmp(fr, 'NOT MEASURABLE')));
fprintf('FAIL (core): %s\nNOT MEASURABLE (core): %s\nFAIL (robust): %s\n', strjoin(fail_c, ', '), ...
    strjoin(nm_c, ', '), strjoin(fail_r, ', '));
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
fprintf('DECISION G1c: %s\n', v);
S = struct('tags', {tags}, 'Sh', Sh, 'St', St, 'S0', S0, 'dV', dV, 'Ab', Ab, 'Fl', Fl, 'verdict', {V}, ...
    'decision', v);
end

function y = dtr(t, x)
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
