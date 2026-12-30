function R = check_a1b()
%CHECK_A1B Stage A1b: PCRB of the fused model vs the P2 estimators (A1b_criteria.md, T6).
%   Moderate class (gating): per feasible P2 dev seed, the bound's optimal-filter escape
%   distance in the E0 version (B_E0, vs S0) and the O3 version (B_O3, vs O3, T_cal 40 s);
%   pass if the median ratios are <= 1.1 for W = 20 and 50 m. Reported: S1, S2 / B_E0, B_E0 with
%   the gust off and with the IMU off, and the light class with a fitted Dryden.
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
it = 2;
Np = 200;
R = struct();
ok = true;
T = textscan(fileread(fullfile(root, 'data', 'motus_days.csv')), '%s %s %f %f %f %f %f %s', 'Delimiter', ',', 'HeaderLines', 1);
for cls = {'moderate', 'light'}
    F = dir(fullfile(root, 'results', 'p2', ['main_' cls{1} '_*.mat']));
    Q = struct('seed', [], 'S0', [], 'S1', [], 'S2', [], 'O3', [], 'BE', [], 'BO', [], 'Bg', [], 'Bi', []);
    for i = 1:numel(F)
        L = load(fullfile(F(i).folder, F(i).name));
        r = L.r;
        if r.infeasible
            continue;
        end
        if strcmp(cls{1}, 'moderate')
            wb = r.params.wbar;
            sg = r.params.sigma_u;
        else
            wb = r.params.w_mean;
            day = r.params.wind_source.file(end - 19:end - 10);
            sg = T{4}(strcmp(T{1}, day));   % the day's median 10-min std (MoTUS, 20 m)
        end
        P = a1b_params(p, c, n, 5, wb, sg);
        j = numel(Q.seed) + 1;
        Q.seed(j) = r.seed;
        for iW = 1:2
            Q.S0(j, iW) = r.mis.S0(iW).Lc;
            Q.S1(j, iW) = r.mis.S1(iW, it).Lc;
            Q.S2(j, iW) = r.mis.S2(iW, it).Lc;
            Q.O3(j, iW) = r.mis.O3(iW, it).Lc;
        end
        B = a1b_bound(P, [], Ws, Np, r.seed);
        Q.BE(j, :) = B.Lmed.';
        B = a1b_bound(P, P.ix_reset_O3, Ws, Np, r.seed);
        Q.BO(j, :) = B.Lmed.';
        if strcmp(cls{1}, 'moderate')
            Pg = P;
            Pg.gust_off = 1;
            B = a1b_bound(Pg, [], Ws, Np, r.seed);
            Q.Bg(j, :) = B.Lmed.';
            Pi = P;
            Pi.imu_off = 1;
            B = a1b_bound(Pi, [], Ws, Np, r.seed);
            Q.Bi(j, :) = B.Lmed.';
        end
    end
    fprintf('\n=== %s: %d seeds\n', cls{1}, numel(Q.seed));
    for iW = 1:2
        rE = median(Q.S0(:, iW)./Q.BE(:, iW));
        rO = median(Q.O3(:, iW)./Q.BO(:, iW));
        pass = rE <= 1.1 && rO <= 1.1;
        if strcmp(cls{1}, 'moderate')
            ok = ok && pass;
            tag = ['T6 ' pf(pass)];
        else
            tag = 'reported';
        end
        fprintf(['W %d: median B_E0 %.0f m, B_O3 %.0f m | S0/B_E0 %.2f, S1/B_E0 %.2f, S2/B_E0 %.2f | ' ...
            'O3/B_O3 %.2f -> %s\n'], Ws(iW), median(Q.BE(:, iW)), median(Q.BO(:, iW)), rE, ...
            median(Q.S1(:, iW)./Q.BE(:, iW)), median(Q.S2(:, iW)./Q.BE(:, iW)), rO, tag);
        if strcmp(cls{1}, 'moderate')
            fprintf('      B_E0 with the gust off %.0f m (IMU-limited), with the IMU off %.0f m (wind-limited)\n', ...
                median(Q.Bg(:, iW)), median(Q.Bi(:, iW)));
        end
    end
    R.(cls{1}) = Q;
end
R.ok = ok;
save(fullfile(root, 'results', 'a1b_summary.mat'), 'R', '-v7');
fprintf('\nA1b T6 (moderate, both W): %s (T5 in tests/test_a1b.m)\n', pf(ok));
end

function s = pf(b)
if b
    s = 'PASS';
else
    s = 'FAIL';
end
end
