function S = e1a_summary(od)
%E1A_SUMMARY Stage E1a (analysis/staged/env/E1a_criteria.md): the new estimator E1g in the GNSS phase.
%   G1b  gust intensity of E1g at the loss (its own online value, log row 30; abstention row 31), the
%        G1 cells and the G1 rule; the G1 statistic with E0's air velocity (G1_STAT) on the same flights
%        and kdall (bank member 1, drag scale at the first post-loss log sample) are printed as references.
%   G2   drag scale of E1g at the loss (rows 25:29), set K (5 m/s, N = 50): per flight the relative error
%        projected on the mean air flow, e_p = sum_i a_i (kd_hat_i / kd_i - 1), a = V_t.^2 / |V_t|^2
%        (V_t truth mean air velocity, body; evaluation only), and its 2-sigma coverage from the filter
%        covariance (c = a ./ kd: sigma^2 = c' P c). Per cell: PASS(W) if median |e_p| <= eps_W,
%        eps_W = (W / 4) / (0.5 (v_air / V) L*_W)  (v_air the cell's median truth air speed, V the path
%        speed, L*_W E0's median safe distance of stage P2 for the wind class). The prior (kd_hat = 1)
%        and kdall (bank member 1, drag scale at the first post-loss log sample) are printed as references.
if nargin < 1 || isempty(od)
    od = fullfile('results', 'env');
end
root = add_project_paths();
addpath(fullfile(root, 'experiments', 'wpr'));
addpath(fullfile(root, 'experiments', 'wpn'));
p = params_default();
w = wpr_params(p);
[~, ss, ck, sk, ~, ~, win, core, robust] = e1a_cells();
an = p.drag.D2(2, 2)/p.drag.D2(1, 1);   % [-] SOURCE: CB Sec. IV-B, D2_yy / D2_xx (as G1)
V_ab = p.wind.V_min;                % [m/s] SOURCE: params_default V_min (as G1)
lo = 0.77;                          % [-] CHECK: G1 ratio band
hi = 1.30;                          % [-] CHECK
s_lo = 0.3;                         % [m/s] CHECK: absolute rule below
e_abs = 0.1;                        % [m/s] CHECK
ab_max = 0.5;                       % [-] CHECK: NOT MEASURABLE share
nm_max = 0.2;                       % [-] CHECK: share of core cells allowed NOT MEASURABLE
Wv = [20 50];                       % [m] CHECK: corridor widths of stage P2
Lst = [73 117; 65 103];             % [m] SOURCE: P2.md main table, E0 (S0) median L*_cross: light W 20 / 50; moderate W 20 / 50
cls_mod = {'moderate', 'strong'};   % CHECK: winds of the moderate class (the others: light class, mean wind 2 m/s)
cov_band = [0.90 0.98];             % [-] CHECK: E1_gates.md G2 coverage
g = struct('an', an, 'V_min', V_ab, 'h', 0.5/p.gnss.rate, 'n_min', 50);   % as G1_SUMMARY
t0w = w.t_straight + w.T_ramp + win(1);
cells = [core, robust];
nc = numel(cells);
ncore = numel(core);
tagk = arrayfun(@(c) ctag(c), ck, 'UniformOutput', false);
tags = cell(1, nc);
nmax = max(numel(ss), numel(sk));
Sh = NaN(nc, nmax);
St = NaN(nc, nmax);
S0 = NaN(nc, nmax);
Ab = false(nc, nmax);
Fl = false(nc, nmax);
In = false(nc, nmax);
Mi = false(nc, nmax);
nk = numel(sk);
K = struct('ep', NaN(numel(ck), nk), 'cv', false(numel(ck), nk), 'ep0', NaN(numel(ck), nk), ...
    'va', NaN(numel(ck), nk), 'fl', false(numel(ck), nk), 'epk', NaN(numel(ck), nk));
cnt = struct('miss', 0, 'inf', 0, 'div', 0, 'e1bad', 0);
for ic = 1:nc
    c = cells(ic);
    tags{ic} = sprintf('%s_v%d_%s', c.wind, round(c.speed), c.model);
    ik = find(strcmp(tagk, ctag(c)));
    seeds = ss;
    if ~isempty(ik)
        seeds = sk;
    end
    for is = 1:numel(seeds)
        f = fullfile(od, sprintf('e1a_%s_v%d_%s_%s_cl%s_%d.mat', c.wind, round(c.speed), c.model, c.yaw, ...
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
        if ~isempty(ik)
            % G2: drag scale of E1g at the loss
            K.fl(ik, is) = true;
            Vt = mean(tr(10:11, k), 2);
            a = Vt.^2/sum(Vt.^2);
            kt = Z.r.params.kd_true(:);
            kh = e(3:4);
            P = [e(5), e(7); e(7), e(6)];
            K.va(ik, is) = norm(Vt);
            K.ep0(ik, is) = sum(a.*(1./kt - 1));
            if size(Sx.env.kd, 1) >= 4 && size(Sx.env.kd, 2) >= 1
                K.epk(ik, is) = sum(a.*(Sx.env.kd(3:4, 1)./kt - 1));   % kdall (bank member 1) at the loss
            end
            if all(isfinite([kh; P(:)]))
                cc = a./kt;
                K.ep(ik, is) = sum(a.*(kh./kt - 1));
                K.cv(ik, is) = abs(K.ep(ik, is)) <= 2*sqrt(max(cc.'*P*cc, 0));
            else
                cnt.e1bad = cnt.e1bad + 1;
                K.ep(ik, is) = Inf;     % E1g failed: counted as an error, not covered
            end
        end
    end
end
fprintf('E1a: estimator E1g in the GNSS phase (passive, E0 flying); dev seeds K %d-%d, S %d-%d\n', ...
    sk(1), sk(end), ss(1), ss(end));
fprintf('missing %d; infeasible %d; diverged before the loss %d; E1g non-finite at the loss %d\n\n', ...
    cnt.miss, cnt.inf, cnt.div, cnt.e1bad);
fprintf('--- G1b: gust intensity of E1g at the loss (G1 rule) ---\n');
fprintf('%-22s %5s %5s | %-17s | %-21s | %-8s | %s\n', 'cell', 'flown', 'abst', 's_hat / s_true', ...
    'ratio med [IQR]', '|err| med', 'verdict  (G1 with E0''s V, same flights)');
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
    r0 = S0(ic, Fl(ic, :))./St(ic, Fl(ic, :));
    fprintf('%-22s %5d %5d | %6.3f / %6.3f  | %5.2f [%5.2f, %5.2f]   | %6.3f   | %s  (%.2f)\n', tags{ic}, nf, na, ...
        nmedian(Sh(ic, ok)), mt, nmedian(r), q(r, 0.25), q(r, 0.75), nmedian(er), V{ic}, nmedian(r0));
end
ic_c = 1:ncore;
ic_r = ncore + 1:nc;
fc = V(ic_c);
fr = V(ic_r);
bad = @(v) strcmp(v, 'FAIL') | strcmp(v, 'MISSING') | strcmp(v, 'NO READING');
fail_c = tags(ic_c(bad(fc)));
nm_c = tags(ic_c(strcmp(fc, 'NOT MEASURABLE')));
fail_r = tags(ic_r(bad(fr)));
fprintf('\ncore: %d cells; PASS %d, FAIL %d, NOT MEASURABLE %d\n', ncore, sum(strcmp(fc, 'PASS')), ...
    numel(fail_c), numel(nm_c));
fprintf('robust: %d cells; PASS %d, FAIL %d, NOT MEASURABLE %d\n', numel(ic_r), sum(strcmp(fr, 'PASS')), ...
    numel(fail_r), sum(strcmp(fr, 'NOT MEASURABLE')));
fprintf('FAIL (core): %s\nNOT MEASURABLE (core): %s\nFAIL (robust): %s\n', strjoin(fail_c, ', '), ...
    strjoin(nm_c, ', '), strjoin(fail_r, ', '));
nfl = sum(~strcmp(fc, 'NOT FLOWN'));
if nfl > 0 && isempty(fail_c) && numel(nm_c) <= nm_max*nfl
    v1 = 'PASS';
    if isempty(fail_r)
        v1 = 'PASS and ROBUST';
    end
else
    v1 = 'FAIL';
end
fprintf('DECISION G1b: %s\n\n', v1);
fprintf('--- G2: drag scale of E1g at the loss (set K, 5 m/s), error projected on the mean air flow ---\n');
fprintf('%-20s %5s | %6s | %-23s | %7s %7s | %-11s | %s\n', 'cell', 'flown', 'v_air', 'med |e_p| [IQR]', ...
    'eps 20', 'eps 50', 'W20 / W50', 'reference med |e_p|: prior, kdall');
pk = false(numel(ck), 2);
nfk = zeros(numel(ck), 1);
for ik = 1:numel(ck)
    c = ck(ik);
    fl = K.fl(ik, :);
    nfk(ik) = sum(fl);
    if nfk(ik) == 0
        fprintf('%-20s %5d | NOT FLOWN\n', tagk{ik}, 0);
        pk(ik, :) = true;
        continue;
    end
    ic = 1 + any(strcmp(c.wind, cls_mod));
    va = median(K.va(ik, fl));
    ep = abs(K.ep(ik, fl));
    eps_w = (Wv/4)./(0.5*(va/c.speed)*Lst(ic, :));
    pk(ik, :) = median(ep) <= eps_w;
    fprintf('%-20s %5d | %6.2f | %6.3f [%6.3f, %6.3f]  | %7.3f %7.3f | %-4s / %-4s | %6.3f, %6.3f\n', tagk{ik}, ...
        nfk(ik), va, median(ep), q(ep, 0.25), q(ep, 0.75), eps_w(1), eps_w(2), pf(pk(ik, 1)), pf(pk(ik, 2)), ...
        median(abs(K.ep0(ik, fl))), nmedian(abs(K.epk(ik, fl))));
end
cvr = mean(K.cv(K.fl));
fprintf('\ncells PASS at W 20: %d of %d flown; at W 50: %d of %d flown\n', sum(pk(nfk > 0, 1)), sum(nfk > 0), ...
    sum(pk(nfk > 0, 2)), sum(nfk > 0));
fprintf('2-sigma coverage (all flown flights of set K, n = %d): %.3f, band [%.2f, %.2f]\n', sum(K.fl(:)), cvr, ...
    cov_band(1), cov_band(2));
v2 = pf(all(pk(:)) && cvr >= cov_band(1) && cvr <= cov_band(2));
fprintf('DECISION G2: %s\n', v2);
S = struct('tags', {tags}, 'Sh', Sh, 'St', St, 'S0', S0, 'Ab', Ab, 'Fl', Fl, 'verdict', {V}, 'G1b', v1, ...
    'K', K, 'pk', pk, 'coverage', cvr, 'G2', v2);
end

function s = ctag(c)
s = sprintf('%s_v%d_%s', c.wind, round(c.speed), c.model);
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
