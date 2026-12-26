function S = esc_summary()
%ESC_SUMMARY Escape-time feasibility tables and pass rule (analysis/criterion_escape.md).
%   S = ESC_SUMMARY() reads results/esc_<set>_<grade>_<dcase>_part*.mat (ESC_RUN) and
%   writes results/esc_summary.md and .mat. Per IMU grade, drag case and W: T_true,
%   T_chi2 and T_conf per seed (definitions in the criterion), coverage
%   P(T_true >= T_est) with Clopper-Pearson 95% intervals (WPC2_CP), medians; the
%   conformal margin q from the Dryden calibration seeds; the step 0 wind check.
root = add_project_paths();
for d = {'wpr', 'wps', 'wpn', 'wpc2'}
    addpath(fullfile(root, 'experiments', d{1}));
end
p = params_default();
n = wpn_params(p);
e = n.esc;
L = {'# Escape-time feasibility summary (criterion analysis/criterion_escape.md)', ''};
% --- step 0 check ---------------------------------------------------------------------
R = load_runs(root, 'test', 'G1', 'main');
if ~isempty(R)
    ew = arrayfun(@(r) norm(r.res.N2.w_hat(:, 1) - r.res.N2.w_true(:, 1)), R);
    sd = [R.seed];
    L{end + 1} = '## Step 0: |w_hat - w_true| at t_loss (G1, main, instantaneous true wind)';
    for s0 = [92121 92148 92149]
        j = find(sd == s0);
        if ~isempty(j)
            L{end + 1} = sprintf('- seed %d: %.2f m/s (%s)', s0, ew(j), pf(ew(j) < 1)); %#ok<AGROW>
        end
    end
    es = sort(ew);
    L{end + 1} = sprintf('- all %d seeds: median %.2f, 90th pct %.2f, max %.2f m/s; share < 1 m/s %.0f%%', numel(es), ...
        median(es), es(ceil(0.9*numel(es))), es(end), 100*mean(es < 1));
    S.step0 = struct('seed', sd, 'err', ew);
end
% --- escape times ------------------------------------------------------------------------
for g = e.grades
    gr = g{1};
    C = load_runs(root, 'cal', gr, 'main');
    if isempty(C)
        continue;
    end
    L{end + 1} = ''; %#ok<AGROW>
    L{end + 1} = sprintf('## IMU grade %s', gr); %#ok<AGROW>
    L{end + 1} = ''; %#ok<AGROW>
    L{end + 1} = '| W | drag case | N | T_true median (censored) | T_chi2 median | T_conf median | q [s] | cov chi2 [CP 95%] | cov conf [CP 95%] |'; %#ok<AGROW>
    L{end + 1} = '|---|---|---|---|---|---|---|---|---|'; %#ok<AGROW>
    for W = e.W
        [Ttc, Tcc] = times(C, W, e);
        sc = sort(Tcc - Ttc);
        nc = numel(sc);
        q = sc(min(nc, ceil((nc + 1)*(1 - e.alpha))));
        for c = n.drag_cases
            R = load_runs(root, 'test', gr, c{1});
            if isempty(R)
                continue;
            end
            [Tt, Tc] = times(R, W, e);
            Tf = min(120, max(0, Tc - q));
            N = numel(Tt);
            k2 = sum(Tt >= Tc);
            kf = sum(Tt >= Tf);
            ci2 = wpc2_cp(k2, N, 0.05);
            cif = wpc2_cp(kf, N, 0.05);
            r = struct('W', W, 'case', c{1}, 'N', N, 'q', q, 'T_true', Tt, 'T_chi2', Tc, 'T_conf', Tf, ...
                'cov_chi2', k2/N, 'cov_conf', kf/N, 'ci_chi2', ci2, 'ci_conf', cif, 'seeds', [R.seed]);
            S.(gr).(sprintf('W%d', W)).(c{1}) = r;
            L{end + 1} = sprintf('| %d m | %s | %d | %.0f s (%d) | %.0f s | %.0f s | %.0f | %.0f%% [%.0f, %.0f] | %.0f%% [%.0f, %.0f] |', ...
                W, c{1}, N, median(Tt), sum(Tt > 120), median(Tc), median(Tf), q, 100*k2/N, 100*ci2, 100*kf/N, 100*cif); %#ok<AGROW>
        end
        L{end + 1} = sprintf('|  | (calibration, Dryden) | %d | %.0f s (%d) | %.0f s | | | %.0f%% | |', nc, median(Ttc), ...
            sum(Ttc > 120), median(Tcc), 100*mean(Ttc >= Tcc)); %#ok<AGROW>
    end
end
% --- pass rule (current IMU) -------------------------------------------------------------
L{end + 1} = '';
L{end + 1} = '## Pass rule (current IMU G1)';
if isfield(S, 'G1')
    c2 = [];
    cf = [];
    for W = e.W
        fw = sprintf('W%d', W);
        if ~isfield(S.G1, fw)
            continue;
        end
        for c = fieldnames(S.G1.(fw)).'
            r = S.G1.(fw).(c{1});
            c2(end + 1) = r.cov_chi2; %#ok<AGROW>
            cf(end + 1) = r.cov_conf; %#ok<AGROW>
        end
    end
    a = any(c2 < 0.90);
    b = all(cf >= 0.90);
    L{end + 1} = sprintf('- chi2 coverage < 90%% in at least one cell: %s (min %.0f%%)', yesno(a), 100*min(c2));
    L{end + 1} = sprintf('- conformal coverage >= 90%% in every cell: %s (min %.0f%%)', yesno(b), 100*min(cf));
    L{end + 1} = sprintf('- **%s** (%d of 6 cells present)', upper(pf(a && b)), numel(c2));
    S.pass = a && b;
end
S.lines = L;
fid = fopen(fullfile(root, 'results', 'esc_summary.md'), 'w');
fprintf(fid, '%s\n', L{:});
fclose(fid);
save(fullfile(root, 'results', 'esc_summary.mat'), 'S', '-v7');
fprintf('%s\n', L{:});
end

function [Tt, Tc] = times(R, W, e)
% T_true and T_chi2 per run (criterion): first 1 s point beyond W/2; censored 121 / 120.
nr = numel(R);
Tt = zeros(1, nr);
Tc = zeros(1, nr);
for i = 1:nr
    x = R(i).res.N2;
    err = sqrt(sum((x.x_true - x.x_hat).^2, 1));
    nt = size(x.Ppp, 3);
    r95 = zeros(1, nt);
    for j = 1:nt
        r95(j) = sqrt(e.chi2_95*max(eig(x.Ppp(:, :, j))));
    end
    err(~isfinite(err)) = Inf;
    r95(~isfinite(r95)) = Inf;
    a = find(err > W/2, 1);
    b = find(r95 > W/2, 1);
    if isempty(a)
        Tt(i) = 121;
    else
        Tt(i) = a - 1;
    end
    if isempty(b)
        Tc(i) = 120;
    else
        Tc(i) = b - 1;
    end
end
end

function runs = load_runs(root, set, grade, dc)
% All parts of one escape job, ordered by seed.
fs = dir(fullfile(root, 'results', sprintf('esc_%s_%s_%s_part*.mat', set, grade, dc)));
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

function s = pf(b)
if b
    s = 'pass';
else
    s = 'fail';
end
end

function s = yesno(b)
if b
    s = 'yes';
else
    s = 'no';
end
end
