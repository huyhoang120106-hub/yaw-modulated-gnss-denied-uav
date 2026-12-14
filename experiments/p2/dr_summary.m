function S = dr_summary(od)
%DR_SUMMARY Stage DR (analysis/staged/env/DR_criteria.md). Part 1: E1g's drag calibration against the
%   per-seed truth law (relative error of the calibrated drag at the truth mean air velocity, along the air
%   flow; evaluation only). Part 2: the gust intensity of E1g (lag-1, E1g flying, calibrated drag form;
%   the G1 rule) at the loss (its own online value, log row 30; abstention flag row 31), every cell of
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
[conds, seeds, ~, ~, win, core, robust] = dr_cells();
limit_cell = 'dry02_v3_tdb2a+vp220';   % CHECK: the G1c corner accepted by the user as a limit of use (decisions.md 2026-11-14), reported, not decided on
ep90_max = 0.15;                    % [-] CHECK: calibration consistent with the +/-15 % used so far if p90 |e_cal| <= this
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
Ec = NaN(nc, ns);                   % calibration error along the air flow
Cv = NaN(nc, ns);                   % 1 if |e_cal| <= 2 sigma (calibration's own uncertainty)
Co = zeros(nc, 2);                  % calibration not ok; form L chosen
nfl_cal = 0;
cnt = struct('miss', 0, 'inf', 0, 'div', 0);
tags = cell(1, nc);
for ic = 1:nc
    c = conds(ic);
    tags{ic} = sprintf('%s_v%d_%s', c.wind, round(c.speed), c.model);   % model may combine ('sh08+vp085')
    for is = 1:ns
        f = fullfile(od, sprintf('dr_%s_v%d_%s_%s_cl%s_%d.mat', c.wind, round(c.speed), c.model, c.yaw, ...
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
        % part 1: the calibration (evaluation only: truth drag at the truth mean air velocity)
        cl = Sx.env.e1cal;
        Vt = mean(tr(10:11, k), 2);
        nfl_cal = nfl_cal + 1;
        if isempty(cl) || ~cl.ok
            Co(ic, 1) = Co(ic, 1) + 1;
        else
            pr = Z.r.params;
            dt_ = (pr.truth_D1*Vt + norm(Vt)*(pr.truth_D2*Vt))/pr.m_truth;
            if cl.form == 'Q'
                dc = cl.c.*(norm(Vt)*Vt);
            else
                dc = cl.c.*Vt;
                Co(ic, 2) = Co(ic, 2) + 1;
            end
            u = Vt/norm(Vt);
            Ec(ic, is) = (dc.'*u)/(dt_.'*u) - 1;
            se = sqrt(sum((u.^2.*abs(dc)).^2.*cl.sig_rel.^2))/abs(dt_.'*u);
            Cv(ic, is) = abs(Ec(ic, is)) <= 2*se;
        end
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
fprintf('DR: realistic drag (per-seed truth law, B2a); E1g calibrates (figure-eight) and flies; dev seeds %d-%d\n', ...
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
fail_c = fail_c(~strcmp(fail_c, limit_cell));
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
fprintf('DECISION DR part 2 (gust, G1 rule; limit-of-use cell %s reported only): %s\n', limit_cell, v);
e = Ec(isfinite(Ec));
fprintf('\n--- part 1: drag calibration (flown flights %d; not calibrated %d; form L chosen in %d of the calibrated) ---\n', ...
    nfl_cal, sum(Co(:, 1)), sum(Co(:, 2)));
if ~isempty(e)
    fprintf('relative drag error at cruise along the air flow: median %+.3f; |e| median %.3f, p90 %.3f, max %.3f\n', ...
        median(e), median(abs(e)), q(abs(e), 0.9), max(abs(e)));
    fprintf('2-sigma coverage of the calibration''s own uncertainty: %.2f\n', mean(Cv(isfinite(Cv))));
    for iv = {'vp015', 'vp085', 'vp220'}
        kk = ~cellfun(@isempty, strfind(tags, iv{1}));
        ee = Ec(kk, :);
        ee = ee(isfinite(ee));
        fprintf('  %s: |e| median %.3f, p90 %.3f (n %d)\n', iv{1}, median(abs(ee)), q(abs(ee), 0.9), numel(ee));
    end
    v1 = 'CONSISTENT with +/-15 %';
    if q(abs(e), 0.9) > ep90_max
        v1 = 'LARGER than +/-15 % (the measured distribution is carried forward)';
    end
    fprintf('DECISION DR part 1: %s\n', v1);
end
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
