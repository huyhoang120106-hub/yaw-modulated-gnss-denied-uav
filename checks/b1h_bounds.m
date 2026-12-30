function b1h_bounds(part, nparts)
%B1H_BOUNDS Stage B1h (analysis/staged/B1h_criteria.md) per-seed bounds, worker part of nparts.
%   For each seed with an E0 run file: B_true (optimal filter, truth law), B_Q / B_L (optimal
%   filter of the assumed CB quadratic / CB linear law, truth not used) and L_mis (filter of the
%   assumed law run on the truth, A1C_EVAL), 200 paths, W 20 / 50 m. Writes
%   results/b1h/<truth>_<cls>_<seed>.mat; existing files are skipped (resume). Seeds without an
%   E0 file yet are skipped (run again after the strong flights).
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
Np = 200;                    % NUMERIC: Monte Carlo paths (as A1b)
od = fullfile(root, 'results', 'b1h');
if ~exist(od, 'dir')
    mkdir(od);
end
T = textscan(fileread(fullfile(root, 'data', 'motus_days.csv')), '%s %s %f %f %f %f %f %s', 'Delimiter', ',', 'HeaderLines', 1);
L = {'med', 'light', 92151:92200; 'med', 'moderate', 92151:92200; 'med', 'strong', 92101:92200; ...
    'L', 'light', 92151:92175; 'L', 'moderate', 92151:92175; 'Q', 'moderate', 92151:92175};
J = {};
for i = 1:size(L, 1)
    for sd = L{i, 3}
        J(end + 1, :) = {L{i, 1}, L{i, 2}, sd}; %#ok<AGROW>
    end
end
for j = part:nparts:size(J, 1)
    [tr, cls, sd] = J{j, :};
    f = fullfile(od, sprintf('%s_%s_%d.mat', tr, cls, sd));
    fe = fullfile(root, 'results', 'p2', sprintf('g_%s_e0_%s_%d.mat', tr, cls, sd));
    if exist(f, 'file') || ~exist(fe, 'file')
        continue;
    end
    Z = load(fe);
    r = Z.r;
    if r.infeasible
        continue;
    end
    if strcmp(cls, 'light')
        wb = r.params.w_mean;
        day = r.params.wind_source.file(end - 19:end - 10);
        sg = T{4}(strcmp(T{1}, day));
    else
        wb = r.params.wbar;
        sg = r.params.sigma_u;
    end
    P0 = a1b_params(p, c, n, 5, wb, sg);
    Pt = law(P0, tr, p);
    Pq = law(P0, 'Q', p);
    Pl = law(P0, 'L', p);
    t0 = tic;
    R = struct('seed', sd, 'truth', tr, 'cls', cls, 'airspeed', r.airspeed, 'v', P0.v_ground);
    R.Bt = keep(a1b_bound(Pt, [], Ws, Np, sd));
    R.Bq = keep(a1b_bound(Pq, [], Ws, Np, sd));
    R.Bl = keep(a1b_bound(Pl, [], Ws, Np, sd));
    R.Mq = keep(a1c_eval(Pt, Pq, [], Ws, Np, sd));
    R.Ml = keep(a1c_eval(Pt, Pl, [], Ws, Np, sd));
    save(f, 'R', '-v7');
    fprintf('b1h %s %s %d: B_true %s B_Q %s B_L %s L_mis(Q) %s (%.0f s)\n', tr, cls, sd, mat2str(round(R.Bt.Lmed(:).')), ...
        mat2str(round(R.Bq.Lmed(:).')), mat2str(round(R.Bl.Lmed(:).')), mat2str(round(R.Mq.Lmed(:).')), toc(t0));
end
end

function P = law(P, tr, p)
% Known drag law in the mixed form (no drag-parameter uncertainty).
Mg = diag(p.drag.D2(1:2, 1:2));
P.mixed = true;
switch tr
    case 'Q'
        P.D1 = zeros(2);
        P.D2 = diag(Mg);
    case 'L'
        P.D1 = p.drag.linear_fit.D1(1:2, 1:2);    % SOURCE: CB linear fit (as B1b / T_L)
        P.D2 = zeros(2);
    case 'med'
        s = [0.80; 0.75];                          % SOURCE: B2a D5 medians (as B1g T_med)
        P.D1 = diag(s.*Mg*10);
        P.D2 = diag((1 - s).*Mg);
end
P.sD1 = [0; 0];
P.sD2 = [0; 0];
end

function K = keep(B)
K = struct('T', B.T, 'Lmed', B.Lmed);
end
