function R = check_a1c()
%CHECK_A1C Stage A1c: decomposition of the E0-std vs bound gap (A1c_criteria.md, T8, reported).
%   Moderate class, the 46 feasible P2 dev seeds; B_E0 from results/a1b_summary.mat.
root = add_project_paths();
for d = {'wpr', 'wpn'}
    addpath(fullfile(root, 'experiments', d{1}));
end
p = params_default();
w = wpr_params(p);
n = wpn_params(p);
c = sk8_px4_params(p);
p = wpn_sk8px4(p, w, c, 'WORST');
Ws = [20 50];
Np = 200;
A = load(fullfile(root, 'results', 'a1b_summary.mat'));
Q = A.R.moderate;
F = dir(fullfile(root, 'results', 'p2', 'main_moderate_*.mat'));
it = {'a', 'b', 'c', 'd'};
Bx = struct('a', [], 'b', [], 'c', [], 'd', []);
j = 0;
for i = 1:numel(F)
    L = load(fullfile(F(i).folder, F(i).name));
    r = L.r;
    if r.infeasible
        continue;
    end
    j = j + 1;
    assert(Q.seed(j) == r.seed);
    P = a1b_params(p, c, n, 5, r.params.wbar, r.params.sigma_u);
    Pa = P;
    Pa.scale_on = 1;
    Pn = P;                             % E0's nominal gust design
    Pn.sigma = p.wind.sigma_u;
    Pn.V_gust = max(p.wind.mean_speed, n.V_min);
    D = wpn_dryden2(10, P.dt, Pn.sigma, P.L);
    Pn.P0(13:15, 13:15) = D.P0;
    Pd = Pn;
    Pd.scale_on = 1;
    B = a1b_bound(Pa, [], Ws, Np, r.seed);
    Bx.a(j, :) = B.Lmed.';
    B = a1c_eval(P, P, [18 19], Ws, Np, r.seed);
    Bx.b(j, :) = B.Lmed.';
    B = a1c_eval(P, Pn, [], Ws, Np, r.seed);
    Bx.c(j, :) = B.Lmed.';
    B = a1c_eval(Pa, Pd, [18 19 22:25], Ws, Np, r.seed);
    Bx.d(j, :) = B.Lmed.';
    fprintf('seed %d done\n', r.seed);
end
ok = true;
names = {'(a) acc scale/cross-axis', '(b) drag scale not learned', '(c) nominal gust statistics', '(d) all three'};
fprintf('\nmoderate, %d seeds; B_E0 median %.0f / %.0f m, S0 %.0f / %.0f m\n', j, median(Q.BE), median(Q.S0));
for iW = 1:2
    fprintf('W %d:\n', Ws(iW));
    for k = 1:4
        b = Bx.(it{k})(:, iW);
        sh = median(log(Q.BE(:, iW)./b)./log(Q.BE(:, iW)./Q.S0(:, iW)));
        rr = median(Q.S0(:, iW)./b);
        fprintf('   %-30s median %4.0f m | S0/B %.2f | share of the gap explained %.2f\n', names{k}, median(b), rr, sh);
        if k == 1
            t8 = rr <= 1.1;
            ok = ok && t8;
            fprintf('      T8 (a) still a bound: %s\n', pf(t8));
        end
    end
end
R = struct('seed', Q.seed, 'BE', Q.BE, 'S0', Q.S0, 'B', Bx, 'ok', ok);
save(fullfile(root, 'results', 'a1c_summary.mat'), 'R', '-v7');
fprintf('\nA1c (T8; T7 in tests/test_a1c.m): %s\n', pf(ok));
end

function s = pf(b)
if b
    s = 'PASS';
else
    s = 'FAIL';
end
end
