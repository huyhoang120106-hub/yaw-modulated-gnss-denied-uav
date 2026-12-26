function S = ti2e_summary(od)
%TI2E_SUMMARY Stage TI-2E (analysis/staged/env/TI2E_criteria.md): why E0's ground velocity errs along
%   track in the cells without turbulence (truth used only to split the error).
%   Per flight (TI-2 window, flights and abstention), body x:
%     e_g = v_g' - v_t'  (E0's GNSS-aided ground velocity minus the truth air velocity; equal to the
%                         ground-velocity error in calm air)
%     fit e_g = b1 v_t' + b2 a + res,  a = d v_t' / dt
%     sh_in = var(b1 v_t') / var e_g (gain: H5 drag fusion, H7 IMU scale), sh_q = var(b2 a) / var e_g
%     (lag: H6, tau = -b2), R^2 = 1 - var(res) / var e_g
if nargin < 1 || isempty(od)
    od = fullfile('results', 'env');
end
root = add_project_paths();
addpath(fullfile(root, 'experiments', 'wpr'));
addpath(fullfile(root, 'experiments', 'wpn'));
p = params_default();
w = wpr_params(p);
[conds, seeds, ~, ~, win] = ti2_cells();
V_ab = p.wind.V_min;                % [m/s] SOURCE: params_default V_min (as TI-2)
winds = {'calm', 'steady2', 'steady5'};   % CHECK: the cells without turbulence
speeds = [3 5 8];                   % [m/s] CHECK: TI-2 path speeds
r2_min = 0.25;                      % [-] CHECK: below: NEITHER
sh_dom = 0.5;                       % [-] CHECK: share for LAG or GAIN-TYPE
rb_h5 = 2;                          % [-] CHECK: gain growth 8 vs 3 m/s for DRAG-FUSION
rb_h7 = 0.5;                        % [-] CHECK: lower end of the constant-gain band
t0w = w.t_straight + w.T_ramp + win(1);
nw = numel(winds);
nv = numel(speeds);
ns = numel(seeds);
T = NaN(nw, nv, ns, 6);             % b1, tau, sh_in, sh_q, R^2, std(res)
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
            if abs(mean(tr(2, k))) < V_ab
                continue;                   % abstained in TI-2
            end
            t = tr(1, k);
            vt = detr(t, tr(10, k));
            eg = detr(t, tr(6, k)) - vt;
            a = gradient(vt, t);
            A = [vt(:), a(:)];
            b = A\eg(:);
            rs = eg(:) - A*b;
            ve = var(eg);
            T(iw, iv, is, :) = [b(1), -b(2), var(b(1)*vt)/ve, var(b(2)*a)/ve, 1 - var(rs)/ve, std(rs)];
        end
    end
end
fprintf('TI-2E: E0 ground-velocity error along track, e_g = b1 v_t'' + b2 a + res (cells without turbulence)\n\n');
fprintf('%-11s %2s | %7s %7s | %6s %6s %6s | %8s\n', 'cell', 'n', 'b1', 'tau[s]', 'sh_in', 'sh_q', 'R^2', 'std res');
B1 = NaN(nw, nv);
pool = [];
for iw = 1:nw
    for iv = 1:nv
        Q = reshape(T(iw, iv, :, :), ns, 6);
        Q = Q(isfinite(Q(:, 5)), :);
        nm = sprintf('%s_v%d', winds{iw}, speeds(iv));
        if isempty(Q)
            fprintf('%-11s %2d | no flight\n', nm, 0);
            continue;
        end
        B1(iw, iv) = median(abs(Q(:, 1)));
        fprintf('%-11s %2d | %7.3f %7.3f | %6.2f %6.2f %6.2f | %8.4f\n', nm, size(Q, 1), median(Q(:, 1)), ...
            median(Q(:, 2)), median(Q(:, 3)), median(Q(:, 4)), median(Q(:, 5)), median(Q(:, 6)));
        if iw == 1
            pool = [pool; Q]; %#ok<AGROW>
        end
    end
end
if isempty(pool)
    error('ti2e_summary:empty', 'no calm flight: run TI-2 first');
end
r2 = median(pool(:, 5));
sin_ = median(pool(:, 3));
sq = median(pool(:, 4));
b2m = -median(pool(:, 2));
Rb = B1(1, 3)/B1(1, 1);
if r2 < r2_min
    v = 'NEITHER (not tied to the vehicle''s own motion)';
elseif sq >= sh_dom && b2m < 0
    v = 'LAG (H6)';
elseif sin_ >= sh_dom
    if Rb >= rb_h5
        v = 'GAIN-TYPE: DRAG-FUSION (H5)';
    elseif Rb >= rb_h7
        v = 'GAIN-TYPE: CONSTANT GAIN (H7)';
    else
        v = 'GAIN-TYPE: UNDETERMINED';
    end
else
    v = 'MIXED';
end
fprintf('\nCalm cells pooled (%d flights): R^2 %.2f, sh_in %.2f, sh_q %.2f, median b2 %.3f s, R_b = |b1| 8 / 3 m/s %.2f\n', ...
    size(pool, 1), r2, sin_, sq, b2m, Rb);
fprintf('DECISION: %s\n', v);
S = struct('T', T, 'r2', r2, 'sh_in', sin_, 'sh_q', sq, 'b2', b2m, 'Rb', Rb, 'verdict', v);
end

function y = detr(t, x)
% Remove the least-squares line (row out).
A = [ones(numel(t), 1), (t(:) - mean(t))];
y = (x(:) - A*(A\x(:))).';
end
