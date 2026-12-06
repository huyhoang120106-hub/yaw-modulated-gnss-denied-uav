function S = ti2d_summary(od)
%TI2D_SUMMARY Stage TI-2D (analysis/staged/env/TI2D_criteria.md): split TI-2's false gust floor in the
%   cells without turbulence into a ground side, an air side and a cross term (truth used only to split).
%   Per flight (TI-2 window, flights and abstention), with v_t the truth air velocity (body, rows 10:11):
%     e_g = v_g' - v_t'                         ground side (H1 GNSS-aided velocity noise, H4 heading)
%     e_a = v_a' - v_t',  v_a' = -J^-1 M^-1 f'   air side
%     2 s_hat^2 = var g'_x + var g'_y - tr C_n = G + A_m + A_c + X,  g' = e_g - e_a
%       G   = sum_i var e_g,i
%       A_m = variance of the least-squares part of e_a linear in v_t'      (H2 drag-matrix mismatch)
%       A_c = variance of the rest of e_a minus tr C_n                      (H3 coloured noise)
%       X   = -2 sum_i cov(e_g,i, e_a,i)                                    (cross term)
if nargin < 1 || isempty(od)
    od = fullfile('results', 'env');
end
root = add_project_paths();
addpath(fullfile(root, 'experiments', 'wpr'));
addpath(fullfile(root, 'experiments', 'wpn'));
p = params_default();
w = wpr_params(p);
[conds, seeds, ~, ~, win] = ti2_cells();
an = p.drag.D2(2, 2)/p.drag.D2(1, 1);   % [-] SOURCE: CB Sec. IV-B, D2_yy / D2_xx (as TI-2)
V_ab = p.wind.V_min;                % [m/s] SOURCE: params_default V_min (as TI-2)
winds = {'calm', 'steady2', 'steady5'};   % CHECK: the cells without turbulence
speeds = [3 5 8];                   % [m/s] CHECK: TI-2 path speeds
fails = {'calm_v8', 'steady2_v8', 'steady5_v3', 'steady5_v5', 'steady5_v8'};   % CHECK: TI-2 FAIL cells (TI2.md)
s_dom = 0.5;                        % [-] CHECK: share for DOMINANT
s_con = 0.25;                       % [-] CHECK: share for CONTRIBUTES
s_out = 0.1;                        % [-] CHECK: share below which RULED OUT
ry_h = 3;                           % [-] CHECK: across / along ratio for heading-type
rv_h = 2;                           % [-] CHECK: calm 8 / 3 m/s growth for heading-type
rv_n = [0.5 2];                     % [-] CHECK: calm growth band for noise-type
tol = 1e-9;                         % [-] CHECK: identity residual, relative
t0w = w.t_straight + w.T_ramp + win(1);
nw = numel(winds);
nv = numel(speeds);
ns = numel(seeds);
T = NaN(nw, nv, ns, 9);             % G, A_m, A_c, X, 2 s_hat^2, G_x, G_y, |V_g|, s_hat
res = 0;
for iw = 1:nw
    for iv = 1:nv
        ic = find(strcmp({conds.wind}, winds{iw}) & [conds.speed] == speeds(iv) & strcmp({conds.model}, 'base'));
        c = conds(ic);
        tag = sprintf('%s_v%d_%s_%s', c.wind, round(c.speed), c.model, c.yaw);
        for is = 1:ns
            f = fullfile(od, sprintf('ti2_%s_cl%s_%d.mat', tag, c.main, seeds(is)));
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
                continue;                   % abstained in TI-2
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
            T(iw, iv, is, :) = [G, Am, Ac, X, tot, var(eg(1, :)), var(eg(2, :)), ...
                norm(mean(tr(6:7, k), 2)), sqrt(max(tot/2, 0))];
        end
    end
end
fprintf('TI-2D: split of the false gust floor in the cells without turbulence (TI-2 flights)\n');
fprintf('identity residual (max, relative): %.2e -> %s\n\n', res, pf(res <= tol, 'VALID', 'INVALID'));
fprintf('%-11s %2s | %6s | %8s %8s %8s %8s | %6s %6s %6s %6s | %5s | %5s\n', 'cell', 'n', 's_hat', ...
    'G', 'A_m', 'A_c', 'X', 'shG', 'shAm', 'shAc', 'shX', 'R_y', '|Vg|');
fprintf('%-11s %2s | %6s | %35s | %27s |\n', '', '', '[m/s]', 'median terms [m^2/s^2]', 'median shares of 2 s_hat^2');
Gm = NaN(nw, nv);
pool = [];
for iw = 1:nw
    for iv = 1:nv
        Q = reshape(T(iw, iv, :, :), ns, 9);
        Q = Q(isfinite(Q(:, 5)), :);
        nm = sprintf('%s_v%d', winds{iw}, speeds(iv));
        if isempty(Q)
            fprintf('%-11s %2d | no flight\n', nm, 0);
            continue;
        end
        sh = Q(:, 1:4)./Q(:, 5);
        ry = Q(:, 7)./Q(:, 6);
        Gm(iw, iv) = median(Q(:, 1));
        fprintf('%-11s %2d | %6.3f | %8.5f %8.5f %8.5f %8.5f | %6.2f %6.2f %6.2f %6.2f | %5.2f | %5.2f\n', nm, ...
            size(Q, 1), median(Q(:, 9)), median(Q(:, 1)), median(Q(:, 2)), median(Q(:, 3)), median(Q(:, 4)), ...
            median(sh(:, 1)), median(sh(:, 2)), median(sh(:, 3)), median(sh(:, 4)), median(ry), median(Q(:, 8)));
        if any(strcmp(nm, fails))
            pool = [pool; sh, ry]; %#ok<AGROW>
        end
    end
end
fprintf('\nsteady minus calm, median G [m^2/s^2] (H4 wind part):\n');
for iv = 1:nv
    fprintf('  %d m/s: steady2 %+.5f, steady5 %+.5f\n', speeds(iv), Gm(2, iv) - Gm(1, iv), Gm(3, iv) - Gm(1, iv));
end
if isempty(pool)
    error('ti2d_summary:empty', 'no flight in the FAIL cells: run TI-2 first');
end
names = {'G (ground side: H1/H4)', 'A_m (drag-matrix mismatch: H2)', 'A_c (coloured noise: H3)', 'X (cross term)'};
fprintf('\nAttribution over the five FAIL cells (%d flights pooled), median share of 2 s_hat^2:\n', size(pool, 1));
V = cell(1, 4);
for j = 1:4
    m = median(pool(:, j));
    if m >= s_dom
        V{j} = 'DOMINANT';
    elseif m >= s_con
        V{j} = 'CONTRIBUTES';
    elseif m < s_out
        V{j} = 'RULED OUT';
    else
        V{j} = 'MINOR';
    end
    fprintf('  %-32s %6.2f  %s\n', names{j}, m, V{j});
end
Ry = median(pool(:, 5));
Rv = Gm(1, 3)/Gm(1, 1);
if Ry >= ry_h && Rv >= rv_h
    gs = 'HEADING-TYPE (H4)';
elseif Ry >= 1/ry_h && Ry <= ry_h && Rv >= rv_n(1) && Rv <= rv_n(2)
    gs = 'NOISE-TYPE (H1)';
else
    gs = 'MIXED / UNDETERMINED';
end
fprintf('Ground side: R_y = %.2f (across / along), R_v = %.2f (calm G, 8 vs 3 m/s) -> %s\n', Ry, Rv, gs);
S = struct('T', T, 'res', res, 'shares', median(pool(:, 1:4), 1), 'verdict', {V}, 'Ry', Ry, 'Rv', Rv, ...
    'ground', gs);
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
