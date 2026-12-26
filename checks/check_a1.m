function R = check_a1()
%CHECK_A1 Stage A1 tightness tests T3, T4 and reported quantities (analysis/staged/A1_criteria.md).
%   Needs results/p2/main_*.mat (P2 dev) and results/a1/motus_floor.csv (EMPIRICAL_FLOOR.PY).
root = add_project_paths();
addpath(fullfile(root, 'bound'));
for d = {'wpr', 'wpn'}
    addpath(fullfile(root, 'experiments', d{1}));
end
p = params_default();
n = wpn_params(p);
v = 5;
Ws = [20 50];
it = 2;                             % T_cal = 40 s
L = mil_low_altitude(n.test_alt, p.wind.mil);
R = struct();
ok = true;
% --- T3: light, MoTUS floor ---------------------------------------------------------------
M = dlmread(fullfile(root, 'results', 'a1', 'motus_floor.csv'), ',', 1, 1);
Lf = v*median(M(:, 2:3));
Lh = v*median(M(:, 4:5));
P2 = load_p2(root, 'light');
fprintf('T3 light: floor median escape distance %.0f / %.0f m (hold predictor %.0f / %.0f m), %d held-out starts\n', ...
    Lf, Lh, size(M, 1));
for iW = 1:2
    o3 = median(P2.O3(:, iW, it));
    q = o3/Lf(iW);
    t3 = q >= 0.6 && q <= 1.1;
    ok = ok && t3;
    fprintf('   W %d: O3 %.0f m, O3/floor %.2f -> %s | S0 %.2f, S1 %.2f, S2 %.2f of the floor\n', Ws(iW), o3, q, ...
        pf(t3), median(P2.S0(:, iW))/Lf(iW), median(P2.S1(:, iW, it))/Lf(iW), median(P2.S2(:, iW, it))/Lf(iW));
    R.T3(iW) = struct('W', Ws(iW), 'floor', Lf(iW), 'hold', Lh(iW), 'O3', o3, 'ratio', q, 'ok', t3);
end
% --- T4: moderate, Dryden floor per seed ----------------------------------------------------
P2 = load_p2(root, 'moderate');
h = 0.1;
K = round(300/h);
Np = 200;
Lfs = NaN(numel(P2.seed), 2);
for s = 1:numel(P2.seed)
    V = max(norm(v*[1; 0] - P2.wbar(:, s)), n.V_min);
    D = wpn_dryden2(V, h, P2.sigma(s), L);
    rs = rand_stream(P2.seed(s));
    x = zeros(3, Np);
    y = zeros(2, Np);
    Tfp = 300*ones(2, Np);
    for k = 1:K
        w0 = D.C*x;
        x = D.Phi*x + D.L*stream_randn(rs, 3, Np);
        y = y + (w0 + D.C*x)/2*h;
        e = sqrt(sum(y.^2, 1));
        for iW = 1:2
            hit = e > Ws(iW)/2 & Tfp(iW, :) == 300;
            Tfp(iW, hit) = k*h;
        end
    end
    Lfs(s, :) = v*median(Tfp, 2).';
end
fprintf('T4 moderate (%d feasible seeds): median floor escape distance %.0f / %.0f m\n', numel(P2.seed), median(Lfs));
for iW = 1:2
    q = median(P2.O3(:, iW, it)./Lfs(:, iW));
    t4 = q >= 0.6 && q <= 1.1;
    ok = ok && t4;
    fprintf('   W %d: median O3/floor %.2f -> %s | S0 %.2f, S1 %.2f, S2 %.2f of the floor\n', Ws(iW), q, pf(t4), ...
        median(P2.S0(:, iW)./Lfs(:, iW)), median(P2.S1(:, iW, it)./Lfs(:, iW)), median(P2.S2(:, iW, it)./Lfs(:, iW)));
    R.T4(iW) = struct('W', Ws(iW), 'floor_median', median(Lfs(:, iW)), 'ratio', q, 'ok', t4);
end
R.ok = ok;
% --- C2 prediction (reported) ----------------------------------------------------------------
vg = [2:0.5:14.5];
Pp = struct('L', L, 'sigma_eps', p.drag.est_rel_error/sqrt(3), 'm', p.uav.m, 'D2', p.drag.D2(1, 1), ...
    'va_max', 14.7, 't', 0.5:0.5:300, 'Z', stream_randn(rand_stream(1), 2, 4000));
cases = {'moderate', 8.24, 0.94; 'light', 1.89, 0.5};
dirs = {'head', [-1; 0]; 'cross', [0; 1]; 'tail', [1; 0]};
fprintf('\nC2 predicted L*(v) (v* = argmax), sigma_b = 0.02 / 0.05 / 0.10 m/s^2:\n');
R.C2 = struct([]);
for c = 1:size(cases, 1)
    Pp.sigma = cases{c, 3};
    for d = 1:3
        for W = Ws
            line = sprintf('  %-8s %-5s W %d:', cases{c, 1}, dirs{d, 1}, W);
            for sb = [0.02 0.05 0.10]
                Pp.sigma_b = sb;
                Ls = a1_speed_law(vg, W, cases{c, 2}*dirs{d, 2}, Pp);
                [lm, im] = max(Ls);
                line = [line, sprintf('  v* %4.1f m/s L* %4.0f m (L*(5) %4.0f)', vg(im), lm, Ls(vg == 5))]; %#ok<AGROW>
                R.C2 = [R.C2, struct('cls', cases{c, 1}, 'dir', dirs{d, 1}, 'W', W, 'sigma_b', sb, 'v', vg, 'L', Ls)];
            end
            fprintf('%s\n', line);
        end
    end
end
save(fullfile(root, 'results', 'a1_summary.mat'), 'R', '-v7');
fprintf('\nA1 (T3, T4; T1, T2 in tests/test_a1.m): %s\n', pf(ok));
end

function P = load_p2(root, cls)
F = dir(fullfile(root, 'results', 'p2', ['main_' cls '_*.mat']));
P = struct('seed', [], 'wbar', [], 'sigma', [], 'S0', [], 'S1', [], 'S2', [], 'O3', []);
for i = 1:numel(F)
    L = load(fullfile(F(i).folder, F(i).name));
    r = L.r;
    if r.infeasible
        continue;
    end
    m = r.mis;
    j = numel(P.seed) + 1;
    P.seed(j) = r.seed;
    P.wbar(:, j) = r.params.wbar;
    P.sigma(j) = r.params.sigma_u;
    for iW = 1:2
        P.S0(j, iW) = m.S0(iW).Lc;
        for it = 1:2
            P.S1(j, iW, it) = m.S1(iW, it).Lc;
            P.S2(j, iW, it) = m.S2(iW, it).Lc;
            P.O3(j, iW, it) = m.O3(iW, it).Lc;
        end
    end
end
end

function s = pf(b)
if b
    s = 'PASS';
else
    s = 'FAIL';
end
end
