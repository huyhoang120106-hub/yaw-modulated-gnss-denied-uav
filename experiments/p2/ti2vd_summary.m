function S = ti2vd_summary(od)
%TI2VD_SUMMARY Stage TI-2VD (analysis/staged/env/TI2VD_criteria.md): where motor vibration enters
%   TI-2's gust intensity. Pairs each TI-2V flight with TI-2's 'base' flight of the same wind and seed
%   (5 m/s), and splits the excess 2 s_hat^2 (truth used only to split). Per flight, body x/y:
%     e_g = v_g' - v_t'   ground side (E0's ground velocity minus truth air velocity; holds the gust)
%     e_a = v_a' - v_t'   air side,  v_a' = -J^-1 M^-1 f'
%     2 s_hat^2 = G + A_m + A_c + X  (as TI-2D: G = sum var e_g, A_m = part of e_a linear in v_t',
%                A_c = rest of e_a minus tr C_n, X = -2 sum cov(e_g, e_a))
%   Excess D = term(vibration flight) - term(base flight); shares D_term / D_tot.
if nargin < 1 || isempty(od)
    od = fullfile('results', 'env');
end
root = add_project_paths();
addpath(fullfile(root, 'experiments', 'wpr'));
addpath(fullfile(root, 'experiments', 'wpn'));
p = params_default();
w = wpr_params(p);
[~, seeds, ~, ~, win] = ti2v_cells();
an = p.drag.D2(2, 2)/p.drag.D2(1, 1);   % [-] SOURCE: CB Sec. IV-B, D2_yy / D2_xx (as TI-2)
V_ab = p.wind.V_min;                % [m/s] SOURCE: params_default V_min (as TI-2)
winds = {'dry05', 'dry10', 'vk05', 'light', 'moderate'};   % CHECK: the TI-2V cells that flew
models = {'base', 'vp015', 'vp085', 'vp280'};              % CHECK: base = TI-2 flight, same seed
dec = 3;                            % CHECK: decision on vp085 (the 5 core FAIL cells, TI2V.md)
s_dom = 0.5;                        % [-] CHECK: share for DOMINANT
s_con = 0.25;                       % [-] CHECK: share for CONTRIBUTES
s_out = 0.1;                        % [-] CHECK: share below which RULED OUT
tol = 1e-9;                         % [-] CHECK: identity residual, relative
t0w = w.t_straight + w.T_ramp + win(1);
nw = numel(winds);
nm = numel(models);
ns = numel(seeds);
T = NaN(nw, nm, ns, 9);             % G, A_m, A_c, X, tot, G_x, G_y, sd b_a', jitter of v_g
res = 0;
for iw = 1:nw
    for im = 1:nm
        for is = 1:ns
            if im == 1
                f = fullfile(od, sprintf('ti2_%s_v5_base_Y0_clstd_%d.mat', winds{iw}, seeds(is)));
            else
                f = fullfile(od, sprintf('ti2v_%s_v5_%s_Y0_clstd_%d.mat', winds{iw}, models{im}, seeds(is)));
            end
            if ~exist(f, 'file')
                continue;
            end
            Z = load(f);
            if ~isfield(Z.r, 'mis')
                continue;
            end
            S0 = Z.r.mis.S0(1);
            if isfinite(S0.diverged) && S0.diverged < Z.r.t_loss
                continue;
            end
            tr = S0.env.tr;
            k = tr(1, :) >= t0w & tr(1, :) < Z.r.t_loss;
            if sum(k) < 100
                continue;
            end
            t = tr(1, k);
            F = tr(14:15, k) - tr(16:17, k);
            V = mean(tr(2:3, k), 2);
            if abs(V(1)) < V_ab
                continue;                   % abstained in TI-2 / TI-2V
            end
            nV = norm(V);
            fm = mean(F, 2);
            mx = -fm(1)/(nV*V(1));
            M = diag([mx, mx*an]);
            J = nV*eye(2) + V*V.'/nV;
            Fp = [detr(t, F(1, :)); detr(t, F(2, :))];
            va = -(J\(M\Fp));
            vg = [detr(t, tr(6, k)); detr(t, tr(7, k))];
            vt = [detr(t, tr(10, k)); detr(t, tr(11, k))];
            ba = [detr(t, tr(16, k)); detr(t, tr(17, k))];
            n2 = [var(diff(F(1, :))), var(diff(F(2, :)))]/2;
            Ji = J\eye(2);
            Cn = Ji*(M\diag(n2)/M)*Ji.';
            eg = vg - vt;
            ea = va - vt;
            g = vg - va;
            B = (ea*vt.')/(vt*vt.');
            em = B*vt;
            er = ea - em;
            G = var(eg(1, :)) + var(eg(2, :));
            Am = var(em(1, :)) + var(em(2, :));
            Ac = var(er(1, :)) + var(er(2, :)) - trace(Cn);
            X = -2*(cv(eg(1, :), ea(1, :)) + cv(eg(2, :), ea(2, :)));
            tot = var(g(1, :)) + var(g(2, :)) - trace(Cn);
            res = max(res, abs(G + Am + Ac + X - tot)/max(abs(tot), eps));
            jit = sqrt((var(diff(tr(6, k))) + var(diff(tr(7, k))))/4);
            T(iw, im, is, :) = [G, Am, Ac, X, tot, var(eg(1, :)), var(eg(2, :)), ...
                sqrt((var(ba(1, :)) + var(ba(2, :)))/2), jit];
        end
    end
end
fprintf('TI-2VD: where vibration enters TI-2''s gust intensity (TI-2V flights paired with TI-2 base, 5 m/s)\n');
fprintf('identity residual (max, relative): %.2e -> %s\n\n', res, pf(res <= tol, 'VALID', 'INVALID'));
fprintf('%-15s %2s | %8s | %8s %8s %8s %8s | %6s %6s %6s %6s | %5s | %7s %7s\n', 'cell', 'n', 'D tot', ...
    'D G', 'D A_m', 'D A_c', 'D X', 'shG', 'shAm', 'shAc', 'shX', 'R_y', 'sd b_a''', 'jit v_g');
fprintf('%-15s %2s | %44s | %27s | %5s | %15s\n', '', '', 'median excess over base [m^2/s^2]', ...
    'median shares of D tot', 'D G_y/x', 'median [m/s^2, m/s]');
pool = [];
for im = 1:nm
    for iw = 1:nw
        Q = reshape(T(iw, im, :, :), ns, 9);
        Qb = reshape(T(iw, 1, :, :), ns, 9);
        ok = isfinite(Q(:, 5)) & isfinite(Qb(:, 5));
        nmc = sprintf('%s_%s', winds{iw}, models{im});
        if ~any(ok)
            fprintf('%-15s %2d | no paired flight\n', nmc, 0);
            continue;
        end
        D = Q(ok, 1:7) - Qb(ok, 1:7);
        if im == 1
            fprintf('%-15s %2d | %8s | %35s | %27s | %5s | %7.4f %7.4f\n', nmc, sum(ok), 'ref', '', '', '', ...
                median(Q(ok, 8)), median(Q(ok, 9)));
            continue;
        end
        sh = D(:, 1:4)./D(:, 5);
        ry = D(:, 7)./D(:, 6);
        fprintf('%-15s %2d | %8.4f | %8.4f %8.4f %8.4f %8.4f | %6.2f %6.2f %6.2f %6.2f | %5.2f | %7.4f %7.4f\n', ...
            nmc, sum(ok), median(D(:, 5)), median(D(:, 1)), median(D(:, 2)), median(D(:, 3)), median(D(:, 4)), ...
            median(sh(:, 1)), median(sh(:, 2)), median(sh(:, 3)), median(sh(:, 4)), median(ry), ...
            median(Q(ok, 8)), median(Q(ok, 9)));
        if im == dec
            pool = [pool; sh]; %#ok<AGROW>
        end
    end
end
if isempty(pool)
    error('ti2vd_summary:empty', 'no paired vp085 flight: run TI-2 and TI-2V first');
end
names = {'D G (ground side: V1)', 'D A_m (drag-matrix scaling)', 'D A_c (coloured accel path: V2)', ...
    'D X (cross term)'};
fprintf('\nAttribution over the five vp085 cells (%d paired flights pooled), median share of D tot:\n', size(pool, 1));
V = cell(1, 4);
m = median(pool, 1);
for j = 1:4
    if m(j) >= s_dom
        V{j} = 'DOMINANT';
    elseif m(j) >= s_con
        V{j} = 'CONTRIBUTES';
    elseif m(j) < s_out
        V{j} = 'RULED OUT';
    else
        V{j} = 'MINOR';
    end
    fprintf('  %-34s %6.2f  %s\n', names{j}, m(j), V{j});
end
if res > tol
    v = 'INVALID';
elseif m(1) >= s_dom
    v = 'GROUND SIDE (V1): vibration enters E0''s ground velocity';
elseif m(3) >= s_dom
    v = 'COLOURED ACCELEROMETER PATH (V2)';
elseif m(2) >= s_dom
    v = 'DRAG-MATRIX SCALING';
elseif m(4) >= s_dom
    v = 'CROSS TERM';
else
    v = 'MIXED';
end
fprintf('DECISION: %s\n', v);
S = struct('T', T, 'res', res, 'shares', m, 'terms', {V}, 'verdict', v);
end

function y = detr(t, x)
% Remove the least-squares line (row out).
A = [ones(numel(t), 1), (t(:) - mean(t))];
y = (x(:) - A*(A\x(:))).';
end

function c = cv(a, b)
% Sample covariance of two rows.
c = sum((a - mean(a)).*(b - mean(b)))/(numel(a) - 1);
end

function s = pf(ok, a, b)
if ok
    s = a;
else
    s = b;
end
end
