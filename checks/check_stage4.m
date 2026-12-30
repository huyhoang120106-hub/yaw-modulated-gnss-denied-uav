function S = check_stage4()
%CHECK_STAGE4 Staged validation, stage 4 (analysis/staged/stage4.md): escape times with E0-std.
%   Reads results/stage4_<WORST|LOWER>_part*.mat (STAGE4_RUN: development seeds 92101-92110, MoTUS
%   v1 days, G1, E0-std unchanged). Cells: drift WORST / LOWER x W = 20, 50 m. Per seed (as
%   analysis/criterion_escape.md): T_true = first tau with |p - p_hat| > W/2 (censored: 121);
%   T_chi2 = first tau with r95 = sqrt(5.991 lambda_max(P)) > W/2 (none: 120). Per cell: median
%   T_true, censored count, median T_chi2/T_true, chi2 coverage P(T_true >= T_chi2).
%   T4.1 censored <= 1 per cell.
%   T4.2 median T_true in [10, 120] s per cell.
%   T4.3 consistency with stage 3 (yes / no per cell): prediction "chi2 coverage < 90%" if the
%        stage 3 MoTUS 90th percentile of |e|/r95 (50 seeds, results/stage3_motus_part*.mat)
%        exceeds 1 at some tau before the cell's median T_true; consistent = the prediction equals
%        the observed (coverage < 90%). The cell's own 90th-percentile curve (10 seeds) is reported.
%   Also lists the seeds with T_true < T_chi2 and their MoTUS day. Writes results/stage4.mat.
root = add_project_paths();
W = [20 50];
q90s3 = q90_curve(load_set(root, 'stage3_motus_part*.mat'));
tau_s3 = find(q90s3 > 1, 1) - 1;
fprintf('Stage 3 MoTUS 90th pct |e|/r95 first > 1 at tau = %d s\n', tau_s3);
fprintf('\n| drift | W | N | T_true median | censored | median T_chi2/T_true | chi2 coverage | T4.1 | T4.2 | stage 3 predicts cov < 90%% | observed cov < 90%% | T4.3 consistent | own 90th pct first > 1 |\n|---|---|---|---|---|---|---|---|---|---|---|---|---|\n');
ok = true(1, 2);
L = {};
for dr = {'WORST', 'LOWER'}
    R = load_set(root, sprintf('stage4_%s_part*.mat', dr{1}));
    assert(numel(R) == 10 && isequal([R.seed], 92101:92110), 'stage 4 %s: needs seeds 92101-92110', dr{1});
    q90 = q90_curve(R);
    tau_own = find(q90 > 1, 1) - 1;
    for Wk = W
        [Tt, Tc] = times(R, Wk);
        cov = mean(Tt >= Tc);
        ncen = sum(Tt > 120);
        mt = median(Tt);
        ok1 = ncen <= 1;
        ok2 = mt >= 10 && mt <= 120;
        pred = ~isempty(tau_s3) && tau_s3 < mt;
        obs = cov < 0.90;
        cons = pred == obs;
        ok = ok & [ok1 ok2];
        S.(dr{1}).(sprintf('W%d', Wk)) = struct('T_true', Tt, 'T_chi2', Tc, 'cov', cov, 'ncen', ncen, 'consistent', cons);
        fprintf('| %s | %d m | %d | %.0f s | %d | %.2f | %.0f%% | %s | %s | %s | %s | %s | %s |\n', dr{1}, Wk, numel(R), mt, ncen, ...
            median(Tc./Tt), 100*cov, pf(ok1), pf(ok2), yn(pred), yn(obs), yn(cons), tstr(tau_own));
        bad = find(Tt < Tc);
        for i = bad
            L{end + 1} = sprintf('%s W %d m: seed %d (%s): T_true %d s < T_chi2 %d s', dr{1}, Wk, R(i).seed, ...
                R(i).wind_source.file(end - 19:end - 10), Tt(i), Tc(i)); %#ok<AGROW>
        end
    end
end
fprintf('\nSeeds with T_true < T_chi2:\n');
fprintf('  %s\n', L{:});
S.ok = ok;
fprintf('\nStage 4: T4.1 %s, T4.2 %s, T4.3 per cell above\n', pf(ok(1)), pf(ok(2)));
save(fullfile(root, 'results', 'stage4.mat'), 'S', '-v7');
end

function [Tt, Tc] = times(R, W)
nr = numel(R);
Tt = zeros(1, nr);
Tc = zeros(1, nr);
for i = 1:nr
    x = R(i).res;
    err = sqrt(sum((x.x_true - x.x_hat).^2, 1));
    err(~isfinite(err)) = Inf;
    r95 = Inf(1, size(x.Ppp, 3));
    for j = 1:numel(r95)
        Pj = x.Ppp(:, :, j);
        if all(isfinite(Pj(:)))
            r95(j) = sqrt(5.991*max(eig(Pj)));
        end
    end
    a = find(err > W/2, 1);
    b = find(r95 > W/2, 1);
    Tt(i) = 121;
    if ~isempty(a)
        Tt(i) = a - 1;
    end
    Tc(i) = 120;
    if ~isempty(b)
        Tc(i) = b - 1;
    end
end
end

function q = q90_curve(R)
% 90th percentile (nearest rank) over the seeds of |e|/r95 at each tau.
nt = size(R(1).res.Ppp, 3);
Q = NaN(numel(R), nt);
for i = 1:numel(R)
    x = R(i).res;
    for j = 1:nt
        Pj = x.Ppp(:, :, j);
        e = x.x_true(:, j) - x.x_hat(:, j);
        if all(isfinite(Pj(:))) && all(isfinite(e))
            Q(i, j) = norm(e)/sqrt(5.991*max(eig(Pj)));
        end
    end
end
q = zeros(1, nt);
for j = 1:nt
    v = sort(Q(isfinite(Q(:, j)), j));
    q(j) = v(max(1, ceil(0.9*numel(v))));
end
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

function s = tstr(t)
if isempty(t)
    s = 'never';
else
    s = sprintf('%d s', t);
end
end

function s = yn(b)
if b
    s = 'yes';
else
    s = 'no';
end
end

function s = pf(b)
if b
    s = 'PASS';
else
    s = 'FAIL';
end
end
