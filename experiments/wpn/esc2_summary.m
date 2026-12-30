function S = esc2_summary()
%ESC2_SUMMARY Escape-time v2 tables and pass rule (analysis/criterion_escape_v2.md).
%   S = ESC2_SUMMARY() reads results/esc2_*.mat (ESC2_RUN) and writes
%   results/esc2_summary.md and .mat: per IMU grade, drag case and W the coverage
%   P(T_true >= T_M) with Clopper-Pearson 95% intervals (WPC2_CP) and the median
%   T_M / T_true for M0 (chi2), M1 (multiplicative split conformal, leave one day out on
%   the measured-wind calibration seeds) and M2 (M1 + online update in seed order);
%   coverage per test day; the pass rule; check (C) with / without take-off sweeps.
root = add_project_paths();
for d = {'wpr', 'wps', 'wpn', 'wpc2'}
    addpath(fullfile(root, 'experiments', d{1}));
end
p = params_default();
n = wpn_params(p);
e = n.esc;
v = n.esc2;
mt = {'M0', 'M1', 'M2'};
S = struct();
L = {'# Escape-time v2 summary (criterion analysis/criterion_escape_v2.md)', ''};
for g = v.grades
    gr = g{1};
    C = load_runs(root, sprintf('esc2_cal_%s_main', gr));
    if isempty(C)
        continue;
    end
    dc = day_of(C);
    L{end + 1} = sprintf('## IMU grade %s (calibration N = %d, %d days)', gr, numel(C), numel(unique(dc))); %#ok<AGROW>
    L{end + 1} = ''; %#ok<AGROW>
    L{end + 1} = '| W | case | N | T_true med | M0: cov [CP] / eff | M1: cov [CP] / eff | M2: cov [CP] / eff | M1 q (median) |'; %#ok<AGROW>
    L{end + 1} = '|---|---|---|---|---|---|---|---|'; %#ok<AGROW>
    for W = e.W
        [Tc_t, Tc_c] = times(C, W, e);
        rc = Tc_t./max(Tc_c, 1);
        cases = n.drag_cases;
        if strcmp(gr, 'G1')
            % sensitivity runs (criterion v2 amendment 2): main drag case, main calibration
            cases = [cases, strcat('main_', v.sens_variants)];
        end
        for c = cases
            R = load_runs(root, sprintf('esc2_test_%s_%s', gr, c{1}));
            if isempty(R)
                continue;
            end
            [Tt, Tc] = times(R, W, e);
            dt = day_of(R);
            [~, o] = sort([R.seed]);
            N = numel(R);
            T = zeros(3, N);
            q1 = zeros(1, N);
            T(1, :) = Tc;
            done_r = [];
            for ii = o
                pool = rc(~strcmp(dc, dt{ii}));
                q1(ii) = cquant(pool, v.alpha);
                T(2, ii) = min(120, q1(ii)*Tc(ii));
                q2 = cquant([pool, done_r], v.alpha);
                T(3, ii) = min(120, q2*Tc(ii));
                done_r(end + 1) = Tt(ii)/max(Tc(ii), 1); %#ok<AGROW>
            end
            row = sprintf('| %d m | %s | %d | %.0f s |', W, c{1}, N, median(Tt));
            for m = 1:3
                k = sum(Tt >= T(m, :));
                ci = wpc2_cp(k, N, 0.05);
                ef = median(T(m, :)./Tt);
                ok = k/N >= v.cov_min && ci(1) >= v.cp_min && ef >= v.eff_min;
                r.(mt{m}) = struct('cov', k/N, 'ci', ci, 'eff', ef, 'ok', ok, 'T', T(m, :));
                row = [row sprintf(' %.1f%% [%.1f, %.1f] / %.2f%s |', 100*k/N, 100*ci, ef, mark(ok))]; %#ok<AGROW>
            end
            row = [row sprintf(' %.2f |', median(q1))]; %#ok<AGROW>
            r.T_true = Tt;
            r.T_chi2 = Tc;
            r.day = dt;
            r.seed = [R.seed];
            if any(strcmp(n.drag_cases, c{1}))
                S.(gr).(sprintf('W%d', W)).(c{1}) = r;
            else
                S.([gr '_sens']).(sprintf('W%d', W)).(c{1}) = r;   % not in the pass rule
            end
            L{end + 1} = row; %#ok<AGROW>
        end
    end
    % coverage per test day (main case, W = 50 m)
    if isfield(S, gr) && isfield(S.(gr), 'W50') && isfield(S.(gr).W50, 'main')
        r = S.(gr).W50.main;
        L{end + 1} = ''; %#ok<AGROW>
        L{end + 1} = sprintf('Coverage per test day (%s, main, W = 50 m), M0 / M1 / M2:', gr); %#ok<AGROW>
        ud = unique(r.day);
        parts = {};
        for k = 1:numel(ud)
            in = strcmp(r.day, ud{k});
            parts{end + 1} = sprintf('%s (n %d): %.0f / %.0f / %.0f%%', ud{k}(1:end), sum(in), ...
                100*mean(r.T_true(in) >= r.M0.T(in)), 100*mean(r.T_true(in) >= r.M1.T(in)), 100*mean(r.T_true(in) >= r.M2.T(in))); %#ok<AGROW>
        end
        L{end + 1} = strjoin(parts, '; '); %#ok<AGROW>
    end
    L{end + 1} = ''; %#ok<AGROW>
end
% --- pass rule ----------------------------------------------------------------------------
L{end + 1} = '## Pass rule (current IMU G1, all 6 cells: coverage >= 90%, CP lower >= 85%, median T_M/T_true >= 0.80)';
if isfield(S, 'G1')
    for m = 2:3
        oks = [];
        for W = e.W
            fw = sprintf('W%d', W);
            if isfield(S.G1, fw)
                for c = fieldnames(S.G1.(fw)).'
                    oks(end + 1) = S.G1.(fw).(c{1}).(mt{m}).ok; %#ok<AGROW>
                end
            end
        end
        S.pass.(mt{m}) = numel(oks) == 6 && all(oks);
        L{end + 1} = sprintf('- %s: %d of %d cells pass -> %s', mt{m}, sum(oks), numel(oks), upper(pf(S.pass.(mt{m})))); %#ok<AGROW>
    end
    S.pass.v2 = S.pass.M1 || S.pass.M2;
    L{end + 1} = sprintf('- **v2: %s**', upper(pf(S.pass.v2)));
end
% --- check (C): take-off sweeps ---------------------------------------------------------------
A = load_runs(root, 'esc2_test_G1_main');
B = load_runs(root, 'esc2_test_G1_main_nosweep');
if ~isempty(A) && ~isempty(B)
    L{end + 1} = '';
    L{end + 1} = '## Check (C): current IMU, main case, with / without take-off sweeps';
    L{end + 1} = '| | N | T_true med W20 / W50 | T_chi2 med W20 / W50 | M0 cov W20 / W50 | wind err at t_loss: median, share < 1 m/s | > 50 m behind the path at t_loss |';
    L{end + 1} = '|---|---|---|---|---|---|---|';
    for X = {A, B; 'with sweeps', 'without'}
        R = X{1};
        [t20, c20] = times(R, 20, e);
        [t50, c50] = times(R, 50, e);
        ew = arrayfun(@(r) norm(r.res.N2.w_hat(:, 1) - r.res.N2.w_true(:, 1)), R);
        lag = arrayfun(@(r) norm(r.res.N2.x_true(:, 1) - r.res.N2.p_ref(:, 1)), R);
        L{end + 1} = sprintf('| %s | %d | %.0f / %.0f s | %.0f / %.0f s | %.0f / %.0f%% | %.2f m/s, %.0f%% | %.0f%% |', X{2}, numel(R), ...
            median(t20), median(t50), median(c20), median(c50), 100*mean(t20 >= c20), 100*mean(t50 >= c50), ...
            median(ew), 100*mean(ew < 1), 100*mean(lag > 50)); %#ok<AGROW>
    end
end
S.lines = L;
fid = fopen(fullfile(root, 'results', 'esc2_summary.md'), 'w');
fprintf(fid, '%s\n', L{:});
fclose(fid);
save(fullfile(root, 'results', 'esc2_summary.mat'), 'S', '-v7');
fprintf('%s\n', L{:});
end

function q = cquant(r, alpha)
% Lower conformal quantile: the floor(alpha (n + 1))-th smallest score, 0 if that is < 1.
r = sort(r(:));
k = floor(alpha*(numel(r) + 1));
if k < 1
    q = 0;
else
    q = r(k);
end
end

function [Tt, Tc] = times(R, W, e)
% T_true and T_chi2 per run (criterion v1): first 1 s point beyond W/2; censored 121 / 120.
nr = numel(R);
Tt = zeros(1, nr);
Tc = zeros(1, nr);
for i = 1:nr
    x = R(i).res.N2;
    err = sqrt(sum((x.x_true - x.x_hat).^2, 1));
    err(~isfinite(err)) = Inf;
    nt = size(x.Ppp, 3);
    r95 = Inf(1, nt);
    for j = 1:nt
        Pj = x.Ppp(:, :, j);
        if all(isfinite(Pj(:)))
            r95(j) = sqrt(e.chi2_95*max(eig(Pj)));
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

function d = day_of(R)
% Day of each run's measured-wind segment, from params.wind_source.file.
d = arrayfun(@(r) regexprep(r.params.wind_source.file, '.*motus_(\d{4}-\d{2}-\d{2})_.*', '$1'), R, 'UniformOutput', false);
end

function runs = load_runs(root, tag)
% All parts of one job (results/<tag>_part*.mat), ordered by seed.
fs = dir(fullfile(root, 'results', [tag '_part*.mat']));
runs = struct([]);
for i = 1:numel(fs)
    S = load(fullfile(fs(i).folder, fs(i).name));
    if isempty(runs)
        runs = S.runs;
    else
        runs = [runs, S.runs]; %#ok<AGROW>
    end
end
if ~isempty(runs)
    [~, o] = sort([runs.seed]);
    runs = runs(o);
end
end

function s = mark(ok)
if ok
    s = ' ✓';
else
    s = '';
end
end

function s = pf(b)
if b
    s = 'pass';
else
    s = 'fail';
end
end
