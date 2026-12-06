function S = ti2_summary(od, drop, set)
%TI2_SUMMARY Stage TI-2 (analysis/staged/env/TI2_criteria.md): horizontal gust intensity from the
%   GNSS-phase accelerometer, two-axis, the vehicle's own ground-velocity fluctuation removed, without
%   the drag scale; every case of TI2_CELLS at once.
%   Per flight, over the straight cruise window of TI2_CELLS, body frame (heading held):
%     f     = acc - b_a_hat (E0), rows 14:15 - 16:17;  V = mean of E0's air velocity (rows 2:3)
%     drag  f = -M |v| v, M = diag(m_x, m_y) unknown (drag scale times D2 / mass);
%           m_x = -mean f_x / (|V| V_x)  (from the mean: the drag scale is not needed),
%           m_y = m_x D2_yy / D2_xx      (airframe anisotropy, CB)
%     air   v' = -J^-1 M^-1 f',  J = |V| I + V V' / |V|   (linearised two-axis quadratic drag)
%     gust  g' = vg' - v'  (vg = E0's GNSS-aided ground velocity, body, rows 6:7; air = ground - wind)
%     noise n_i^2 = var(diff f_i) / 2 per axis (white part, from the data: sensor noise and vibration)
%     s_hat = sqrt(max((var g'_x + var g'_y - tr(C_n)) / 2, 0)),  C_n = J^-1 M^-1 diag(n^2) M^-1 J^-T
%     s_true = sqrt((var w_N + var w_E) / 2), w = truth wind (rows 18:19; evaluation only)
%   (prime = least-squares line removed over the window). The estimator abstains (no s_hat) when
%   |V_x| < p.wind.V_min: too little air flow along body x to scale the drag.
%   Per cell (wind, speed, model): PASS if
%     median s_true >= s_lo:  median of s_hat / s_true in [lo, hi]
%     median s_true <  s_lo:  median of |s_hat - s_true| <= e_abs
%   over the flights that did not abstain; NOT MEASURABLE if >= ab_max of the flown flights abstained.
%   S = TI2_SUMMARY(od, drop) also prints the decision with the winds in cell array DROP left out of
%   the scope (user decision 2026-11-13, analysis/decisions.md: no-turbulence winds are not flown in
%   practice); the decision of the committed criteria (no DROP) is printed first and is unchanged.
if nargin < 1 || isempty(od)
    od = fullfile('results', 'env');
end
if nargin < 2
    drop = {};
end
if nargin < 3 || isempty(set)
    set = 'ti2';                    % 'ti2v': stage TI-2V vibration cells (TI2V_CELLS; core = vib1, robust = vib2)
end
root = add_project_paths();
addpath(fullfile(root, 'experiments', 'wpr'));
addpath(fullfile(root, 'experiments', 'wpn'));
p = params_default();
w = wpr_params(p);
cf = str2func([set '_cells']);
[conds, seeds, ~, ~, win, core, robust] = cf();
an = p.drag.D2(2, 2)/p.drag.D2(1, 1);               % [-] SOURCE: CB Sec. IV-B, D2_yy / D2_xx
V_ab = p.wind.V_min;                % [m/s] SOURCE: params_default V_min (2 m/s): abstain below
lo = 0.77;                          % [-] CHECK: ratio band (+/- 30 %, as TI-1)
hi = 1.30;                          % [-] CHECK
s_lo = 0.3;                         % [m/s] CHECK: below this true intensity the absolute rule applies
e_abs = 0.1;                        % [m/s] CHECK: absolute error allowed below s_lo
ab_max = 0.5;                       % [-] CHECK: cell NOT MEASURABLE if this share of flights abstained
nm_max = 0.2;                       % [-] CHECK: FEASIBLE allows at most this share of core cells NOT MEASURABLE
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
        F = tr(14:15, k) - tr(16:17, k);
        V = mean(tr(2:3, k), 2);
        if abs(V(1)) < V_ab
            Ab(ic, is) = true;
            continue;
        end
        nV = norm(V);
        fm = mean(F, 2);
        mx = -fm(1)/(nV*V(1));
        M = diag([mx, mx*an]);
        J = nV*eye(2) + V*V.'/nV;
        Fp = [detr(t, F(1, :)); detr(t, F(2, :))];
        va = -(J\(M\Fp));
        vg = [detr(t, tr(6, k)); detr(t, tr(7, k))];
        g = vg - va;
        n2 = [var(diff(F(1, :))), var(diff(F(2, :)))]/2;
        Ji = J\eye(2);
        Cn = Ji*(M\diag(n2)/M)*Ji.';
        Sh(ic, is) = sqrt(max((var(g(1, :)) + var(g(2, :)) - trace(Cn))/2, 0));
        Ih = sqrt(max(var(Fp(1, :)) - n2(1), 0))/abs(fm(1));
        S1(ic, is) = Ih*abs(V(1))/2;
    end
end
fprintf('TI-2: horizontal gust intensity, two-axis, ground-velocity fluctuation removed; all cases at once\n');
fprintf('(E0 flying, dev seeds %d-%d) missing %d; infeasible %d; diverged before the loss %d\n\n', ...
    seeds(1), seeds(end), nmiss, ninf, ndiv);
fprintf('%-22s %5s %5s | %-17s | %-21s | %-13s | %s\n', 'cell', 'flown', 'abst', 's_hat / s_true', ...
    'ratio med [IQR]', '|err| med', 'verdict  (TI-1 one-axis ratio)');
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
winds_c = {conds.wind};
v_all = cell(1, 2);
for sc = 1:1 + ~isempty(drop)
    keep = true(1, nc);
    if sc == 2
        keep = ~ismember(winds_c, drop);
        fprintf('\n--- scope of the user decision (2026-11-13): winds left out: %s ---\n', strjoin(drop, ', '));
    end
    core_s = core(keep(core));
    robust_s = robust(keep(robust));
    fc = V(core_s);
    fr = V(robust_s);
    fail_c = tags(core_s(strcmp(fc, 'FAIL') | strcmp(fc, 'MISSING') | strcmp(fc, 'NO READING')));
    nm_c = tags(core_s(strcmp(fc, 'NOT MEASURABLE')));
    fail_r = tags(robust_s(strcmp(fr, 'FAIL') | strcmp(fr, 'MISSING') | strcmp(fr, 'NO READING')));
    nm_r = tags(robust_s(strcmp(fr, 'NOT MEASURABLE')));
    fprintf('\ncore: %d cells; PASS %d, FAIL %d, NOT MEASURABLE %d\n', numel(core_s), sum(strcmp(fc, 'PASS')), ...
        numel(fail_c), numel(nm_c));
    fprintf('robust: %d cells; PASS %d, FAIL %d, NOT MEASURABLE %d\n', numel(robust_s), sum(strcmp(fr, 'PASS')), ...
        numel(fail_r), numel(nm_r));
    fprintf('FAIL (core): %s\nNOT MEASURABLE (core): %s\nFAIL (robust): %s\nNOT MEASURABLE (robust): %s\n', ...
        strjoin(fail_c, ', '), strjoin(nm_c, ', '), strjoin(fail_r, ', '), strjoin(nm_r, ', '));
    fprintf('NOT FLOWN (all flights infeasible): %s\n', strjoin(tags(keep & strcmp(V, 'NOT FLOWN')), ', '));
    nfl = sum(~strcmp(fc, 'NOT FLOWN'));
    if nfl > 0 && isempty(fail_c) && numel(nm_c) <= nm_max*nfl
        v = 'FEASIBLE';
        if isempty(fail_r)
            v = 'FEASIBLE and ROBUST';
        end
    else
        v = 'NOT FEASIBLE';
    end
    fprintf('DECISION: %s\n', v);
    v_all{sc} = v;
end
v = v_all{1};
S = struct('tags', {tags}, 'Sh', Sh, 'St', St, 'S1', S1, 'Ab', Ab, 'Fl', Fl, 'verdict', {V}, 'decision', v, 'decision_scope', v_all{end});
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
