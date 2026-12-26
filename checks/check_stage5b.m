function S = check_stage5b()
%CHECK_STAGE5B Stage 5b, pre-entry recalibration (analysis/staged/criterion_c.md).
%   Reads results/stage5b_<S0|S1_20|S1_40>_part*.mat (STAGE5B_RUN, 50 development seeds).
%   Per W in {20, 50} m: median T_true of S0, S1(20), S1(40), O1 (wind), O2 (tilt + b_a), O3 (all);
%   paired gain against S0, g_i = T_X,i / T_S0,i - 1, gain = median g_i, 95% percentile paired
%   bootstrap CI (2000 resamples, RAND_STREAM(1)); at t_loss (S0, S1): wind error, tilt error,
%   Mahalanobis of tilt, effective accelerometer bias and g dtheta - R db_a.
%   PASS(C) for T_cal: gain >= 0.15 and CI lower > 0 for both W; overall: T_cal 20 or 40.
%   Writes results/stage5b.mat.
root = add_project_paths();
addpath(fullfile(root, 'experiments'));
R0 = load_set(root, 'stage5b_S0_part*.mat');
R20 = load_set(root, 'stage5b_S1_20_part*.mat');
R40 = load_set(root, 'stage5b_S1_40_part*.mat');
sd = 92101:92150;
assert(isequal([R0.seed], sd) && isequal([R20.seed], sd) && isequal([R40.seed], sd), 'stage 5b needs seeds 92101-92150 in every scenario');
assert(isequal([R0.t_loss], [R20.t_loss]) && isequal([R0.t_loss], [R40.t_loss]), 'paired flights must share t_loss');
g = 9.80665;
B = 2000;
rs = rand_stream(1);
U = stream_rand(rs, numel(sd), B);
idx = min(numel(sd), floor(U*numel(sd)) + 1);
pass = struct('T20', true, 'T40', true);
for Wk = [20 50]
    T.S0 = ttrue(R0, Wk, '');
    T.S1_20 = ttrue(R20, Wk, '');
    T.S1_40 = ttrue(R40, Wk, '');
    T.O1 = ttrue(R0, Wk, 'wind');
    T.O2 = ttrue(R0, Wk, 'tilt_ba');
    T.O3 = ttrue(R0, Wk, 'all');
    fprintf('\nW = %d m: median T_true S0 %.0f, S1(20) %.0f, S1(40) %.0f, O1 %.0f, O2 %.0f, O3 %.0f s (censored S0 %d)\n', Wk, ...
        median(T.S0), median(T.S1_20), median(T.S1_40), median(T.O1), median(T.O2), median(T.O3), sum(T.S0 > 120));
    for nm = {'S1_20', 'S1_40', 'O1', 'O2', 'O3'}
        gi = T.(nm{1})./T.S0 - 1;
        gb = zeros(1, B);
        for b = 1:B
            gb(b) = median(gi(idx(:, b)));
        end
        gb = sort(gb);
        ci = [gb(round(0.025*B)), gb(round(0.975*B))];
        S.(sprintf('W%d', Wk)).(nm{1}) = struct('gain', median(gi), 'ci', ci, 'T', T.(nm{1}));
        tag = '';
        if strncmp(nm{1}, 'S1', 2)
            ok = median(gi) >= 0.15 && ci(1) > 0;
            fl = ['T' nm{1}(4:end)];
            pass.(fl) = pass.(fl) && ok;
            tag = sprintf(' -> %s', pf(ok));
        end
        fprintf('  %-6s paired gain vs S0: median %+.1f%% [95%% CI %+.1f, %+.1f]%s\n', nm{1}, 100*median(gi), 100*ci, tag);
    end
    S.(sprintf('W%d', Wk)).S0.T = T.S0;
end
fprintf('\nAt t_loss (median / 90th pct): wind error [m/s], tilt error [mrad], Mahalanobis tilt, b_a, g dtheta - R db_a\n');
for c = {{'S0', R0}, {'S1(20)', R20}, {'S1(40)', R40}}
    m = atloss(c{1}{2}, g);
    S.atloss.(strrep(strrep(c{1}{1}, '(', '_'), ')', '')) = m;
    fprintf('  %-6s %.2f / %.2f | %.1f / %.1f | %.2f / %.2f | %.2f / %.2f | %.2f / %.2f\n', c{1}{1}, q2(m(:, 1)), q2(m(:, 2)), ...
        q2(m(:, 3)), q2(m(:, 4)), q2(m(:, 5)));
end
S.pass = pass;
S.pass_overall = pass.T20 || pass.T40;
fprintf('\nPASS(C): T_cal 20 s %s, T_cal 40 s %s -> overall %s\n', pf(pass.T20), pf(pass.T40), pf(S.pass_overall));
save(fullfile(root, 'results', 'stage5b.mat'), 'S', '-v7');
end

function T = ttrue(R, W, ab)
T = zeros(1, numel(R));
for i = 1:numel(R)
    x = R(i);
    if ~isempty(ab)
        x = R(i).abl.(ab);
    end
    e = sqrt(sum((x.x_true - x.x_hat).^2, 1));
    e(~isfinite(e)) = Inf;
    j = find(e > W/2, 1);
    T(i) = 121;
    if ~isempty(j)
        T(i) = j - 1;
    end
end
end

function m = atloss(R, g)
m = zeros(numel(R), 5);
for i = 1:numel(R)
    a = R(i).at_loss;
    x = a.x;
    P = a.P;
    wh = x(13:14) + x(15:16);
    dth = a.xt(5:6) - x(5:6);
    dba = a.ba_true - x(8:9);
    Rp = rot2d(x(7));
    J = zeros(2, numel(x));
    J(:, 5:6) = g*eye(2);
    J(:, 8:9) = -Rp;
    cv = g*dth - Rp*dba;
    m(i, :) = [norm(wh - a.w_true), 1e3*norm(dth), sqrt(dth.'*(P(5:6, 5:6)\dth)), sqrt(dba.'*(P(8:9, 8:9)\dba)), ...
        sqrt(cv.'*((J*P*J.')\cv))];
end
end

function v = q2(x)
x = sort(x(:));
v = [median(x), x(max(1, ceil(0.9*numel(x))))];
end

function R = load_set(root, pat)
fs = dir(fullfile(root, 'results', pat));
R = struct([]);
for i = 1:numel(fs)
    L = load(fullfile(root, 'results', fs(i).name));
    if isempty(R)
        R = L.runs;
    else
        R = [R, L.runs]; %#ok<AGROW>
    end
end
if ~isempty(R)
    [~, o] = sort([R.seed]);
    R = R(o);
end
end

function s = pf(b)
if b
    s = 'PASS';
else
    s = 'FAIL';
end
end
