function S = check_stage2()
%CHECK_STAGE2 Staged validation, stage 2 (analysis/staged/stage2.md): E0-std at t_loss.
%   Reads results/stage2_part*.mat (STAGE2_RUN: 50 development seeds 92101-92150, v2 design t_loss,
%   MoTUS v1 days, G1, E0-std unchanged). Per seed at t_loss: |w_hat - w_true| with w_hat = mean
%   wind + gust states and w_true the instantaneous true wind (and, reported, its 10 s mean);
%   tilt error (mrad, per axis |e|/sigma and sqrt(e' P^-1 e)); accelerometer bias error (the
%   effective bias including the f_z cross-axis term, which E0's b_a absorbs; and the turn-on
%   bias alone) and gyro bias error, per axis in sigma and as sqrt(e' P^-1 e).
%   T2.1 instantaneous wind error < 1 m/s for >= 90% of the seeds (as the v1 step 0 check).
%   T2.2 no seed above the v1 maximum, 1.88 m/s (instantaneous, as v1).
%   T2.3 (listing, no threshold) the headwind seeds 92121, 92148, 92149 and the 5 worst seeds
%        by tilt sqrt(e' P^-1 e), with the wind statistics of their segment over the GNSS phase
%        [0, t_loss]: speed mean, std, turbulence intensity std/mean, max gust (max - mean).
%   Writes results/stage2.mat.
root = add_project_paths();
addpath(fullfile(root, 'experiments', 'wpn'));
fs = dir(fullfile(root, 'results', 'stage2_part*.mat'));
R = struct([]);
for i = 1:numel(fs)
    L = load(fullfile(root, 'results', fs(i).name));
    if isempty(R)
        R = L.runs;
    else
        R = [R, L.runs]; %#ok<AGROW>
    end
end
[~, o] = sort([R.seed]);
R = R(o);
N = numel(R);
assert(N == 50 && isequal([R.seed], 92101:92150), 'stage 2 needs the 50 seeds 92101-92150');
n = wpn_params(params_default());
mf = fullfile(root, 'results', 'wpn_motus');
W = wpn_wind_data(cellfun(@(dd) fullfile(mf, ['motus_' dd '_anem7.csv']), n.esc2.v1_days, 'UniformOutput', false));
T = zeros(N, 19);
for i = 1:N
    a = R(i).at_loss;
    x = a.x;
    P = a.P;
    wh = x(13:14) + x(15:16);
    ew = norm(wh - a.w_true);
    ew10 = norm(wh - a.w_true10);
    et = a.xt(5:6) - x(5:6);
    st = sqrt(diag(P(5:6, 5:6)));
    mt = sqrt(et.'*(P(5:6, 5:6)\et));
    ea = a.ba_true - x(8:9);
    sa = sqrt(diag(P(8:9, 8:9)));
    ma = sqrt(ea.'*(P(8:9, 8:9)\ea));
    ea0 = a.ba0 - x(8:9);
    ma0 = sqrt(ea0.'*(P(8:9, 8:9)\ea0));
    eg = a.bg_true - x(10:12);
    sg = sqrt(diag(P(10:12, 10:12)));
    mg = sqrt(eg.'*(P(10:12, 10:12)\eg));
    src = R(i).wind_source;
    id = find(strcmp(W.files, src.file));
    seg = W.w{id}(:, src.start:src.start + round(R(i).t_loss*W.fs));
    sp = sqrt(sum(seg.^2, 1));
    T(i, :) = [R(i).seed, R(i).t_loss, ew, ew10, 1e3*norm(et), (abs(et)./st).', mt, (abs(ea)./sa).', ma, ma0, ...
        (abs(eg)./sg).', mg, mean(sp), std(sp)];
    S.gust(i, :) = [std(sp)/mean(sp), max(sp) - mean(sp)];
    S.day{i} = src.file(end - 18:end - 10);
end
S.T = T;
S.cols = {'seed', 't_loss', 'ew_inst', 'ew_10s', 'tilt_mrad', 'tilt_sx', 'tilt_sy', 'tilt_m', 'ba_sx', 'ba_sy', 'ba_m', 'ba0_m', ...
    'bg_sx', 'bg_sy', 'bg_sz', 'bg_m', 'wind_mean', 'wind_std'};
ew = T(:, 3);
ok1 = mean(ew < 1) >= 0.90;
ok2 = all(ew <= 1.88);
fprintf('T2.1 instantaneous wind error < 1 m/s: %d of %d seeds (%.0f%%); 10 s mean: %d of %d: %s\n', sum(ew < 1), N, 100*mean(ew < 1), ...
    sum(T(:, 4) < 1), N, pf(ok1));
fprintf('T2.2 max instantaneous wind error %.2f m/s (seed %d) vs v1 max 1.88: %s\n', max(ew), T(ew == max(ew), 1), pf(ok2));
q = @(v) [median(v), prctile_(v, 90), max(v)];
fprintf('\nSummary (median / 90th pct / max): wind inst %.2f / %.2f / %.2f m/s; wind 10 s %.2f / %.2f / %.2f; tilt %.1f / %.1f / %.1f mrad; tilt sqrt(e''P^-1e) %.2f / %.2f / %.2f;\n', ...
    q(T(:, 3)), q(T(:, 4)), q(T(:, 5)), q(T(:, 8)));
fprintf('  accel bias (effective) %.2f / %.2f / %.2f sigma; accel turn-on bias only %.2f / %.2f / %.2f; gyro bias %.2f / %.2f / %.2f sigma (2-dof / 2-dof / 3-dof Mahalanobis)\n', ...
    q(T(:, 11)), q(T(:, 12)), q(T(:, 16)));
fprintf('  shares within 2 sigma per axis: tilt %.0f%% / %.0f%%, accel %.0f%% / %.0f%%, gyro %.0f%% / %.0f%% / %.0f%%\n', ...
    100*mean(T(:, [6 7 9 10 13 14 15]) < 2, 1));
fprintf('\nPer seed: seed t_loss | w_err inst / 10s [m/s] | tilt mrad, x/y sigma, M | b_a x/y sigma, M (turn-on only M) | b_g x/y/z sigma, M\n');
for i = 1:N
    fprintf('%d %5.1f | %.2f %.2f | %5.1f %4.1f %4.1f %4.1f | %4.1f %4.1f %4.1f (%4.1f) | %4.1f %4.1f %4.1f %4.1f\n', T(i, 1:16));
end
% T2.3 listing
[~, ord] = sort(T(:, 8), 'descend');
worst = ord(1:5).';
head = find(ismember(T(:, 1), [92121 92148 92149])).';
fprintf('\nT2.3 headwind seeds and the 5 worst by tilt sqrt(e''P^-1e); wind over [0, t_loss]: mean, std, TI, max gust [m/s]\n');
for i = [head, worst]
    tagw = '';
    if any(i == head)
        tagw = 'headwind';
    end
    if any(i == worst)
        tagw = strtrim([tagw ' worst-tilt']);
    end
    fprintf('%d (%s, %s): w_err %.2f m/s, tilt %.1f mrad = %.2f sigma; wind %.2f, %.2f, %.2f, %.2f\n', T(i, 1), tagw, S.day{i}, ...
        T(i, 3), T(i, 5), T(i, 8), T(i, 17), T(i, 18), S.gust(i, 1), S.gust(i, 2));
end
fprintf('all 50 seeds, median wind over [0, t_loss]: mean %.2f, std %.2f, TI %.2f, max gust %.2f\n', median(T(:, 17)), median(T(:, 18)), ...
    median(S.gust(:, 1)), median(S.gust(:, 2)));
S.ok = [ok1 ok2];
save(fullfile(root, 'results', 'stage2.mat'), 'S', '-v7');
fprintf('Stage 2: T2.1 %s, T2.2 %s, T2.3 listed\n', pf(ok1), pf(ok2));
end

function v = prctile_(x, p)
% Percentile by the nearest-rank method (no toolbox).
x = sort(x(:));
v = x(max(1, ceil(p/100*numel(x))));
end

function s = pf(b)
if b
    s = 'PASS';
else
    s = 'FAIL';
end
end
