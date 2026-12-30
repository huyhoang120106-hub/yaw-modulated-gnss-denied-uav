function b3_bounds(tag, cls, seeds, part, nparts)
%B3_BOUNDS Stage B3 per-seed PCRB-3D (A3_BOUND, truth law of the run) and, for comparison, the
%   2D bound (A1B_BOUND, same law and wind) of the flights results/p3/<tag>_<cls>_<seed>.mat.
%   Writes results/p3b/<tag>_<cls>_<seed>.mat; existing files and missing / infeasible flights
%   are skipped.
root = add_project_paths();
for d = {'wpr', 'wpn', 'p3d'}
    addpath(fullfile(root, 'experiments', d{1}));
end
p = params_default();
c = sk8_px4_params(p);
n = wpn_params(p);
pw = wpn_sk8px4(p, wpr_params(p), c, 'WORST');
p3 = p3_sk8px4(p3_params(pw), c);
mp = p3_mission_params(pw, p3);
Mg = diag(mp.pl.D2);
od = fullfile(root, 'results', 'p3b');
if ~exist(od, 'dir')
    mkdir(od);
end
for sd = seeds(part:nparts:end)
    f = fullfile(od, sprintf('%s_%s_%d.mat', tag, cls, sd));
    fr = fullfile(root, 'results', 'p3', sprintf('%s_%s_%d.mat', tag, cls, sd));
    if exist(f, 'file') || ~exist(fr, 'file')
        continue;
    end
    Z = load(fr);
    r = Z.r;
    if r.infeasible
        continue;
    end
    switch r.truth
        case 'med'
            sh = [0.80; 0.75; 0.75];
            D1 = diag(sh.*Mg*10);
            D2 = diag((1 - sh).*Mg);
        case 'L'
            D1 = pw.drag.linear_fit.D1;
            D2 = zeros(3);
        otherwise
            D1 = zeros(3);
            D2 = mp.pl.D2;
    end
    P = a3_params(pw, p3, mp, r.wind_mean, r.sigma_u, D1, D2);
    P.sD1 = zeros(3, 1);                 % truth law known (B_true, as B1h)
    P.sD2 = zeros(3, 1);
    P.P0(26:31, 26:31) = 0;
    B = a3_bound(P, [20 50], 200, sd);
    R = struct('seed', sd, 'cls', cls, 'truth', r.truth, 'v', P.v_ground, 'B3', struct('T', B.T, 'Lmed', B.Lmed));
    P2 = a1b_params(pw, c, n, 5, r.wind_mean(1:2), r.sigma_u);
    P2.mixed = true;
    P2.D1 = D1(1:2, 1:2);
    P2.D2 = D2(1:2, 1:2);
    P2.sD1 = [0; 0];
    P2.sD2 = [0; 0];
    B2 = a1b_bound(P2, [], [20 50], 200, sd);
    R.B2 = struct('T', B2.T, 'Lmed', B2.Lmed);
    save(f, 'R', '-v7');
    fprintf('b3 bound %s %s %d: 3D %s 2D %s m\n', tag, cls, sd, mat2str(round(B.Lmed(:).')), mat2str(round(B2.Lmed(:).')));
end
end
