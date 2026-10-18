function E = wpg_estimators(D, p, w, g)
%WPG_ESTIMATORS Run E4, G1, G2, G3 and G3c on the recorded data of one WP-R run.
%   E = WPG_ESTIMATORS(D, p, w, g), D = WPR_SIMULATE(p, w, seed), g = WPG_PARAMS.
%   E0 is D's in-the-loop EKF. Definitions in analysis/decision_criterion_wpg.md.
%   E.(name): x (23 x nl) and Pd (23 x nl) on the log grid (first 23 states),
%   Ppp (2 x 2 x nl), time (filter seconds). The estimators read the sensor data
%   only (D.gyro, D.am, D.gnss, D.z0), never D.xt.
em = D.em;
ix = wpr_index();
E.E0 = struct('x', D.e0.x, 'Pd', D.e0.Pd, 'Ppp', D.e0.Ppp, 'time', D.e0.time);
E.E4 = run_one(D, em, w, g, 'iekf');
E.G1 = run_one(D, em, w, g, 'G1');
E.G2 = run_one(D, em, w, g, 'G2');
E.G3 = run_one(D, em, w, g, 'G3');
E.G3c = run_one(D, em, w, g, 'G3c');
end

function R = run_one(D, em, w, g, kind)
ix = wpr_index();
nk = D.nk;
nl = numel(D.t);
[x, P] = wpr_init(D.z0{1}, D.z0{2}, D.z0{3}, em);
opt = struct('gust_avg', true, 'tau_w', g.tau_w, 'consider', []);
anchor = any(strcmp(kind, {'G2', 'G3', 'G3c'}));
if strcmp(kind, 'G3')
    opt.consider = ix.kd;
elseif strcmp(kind, 'G3c')
    opt.consider = [ix.kd, ix.c];
end
if strcmp(kind, 'iekf')
    T = eye(ix.n);
    for i = 1:numel(ix.world)
        u = ix.world{i};
        T(u, ix.psi) = [x(u(2)); -x(u(1))];
    end
    P = T*P*T.';
end
R.x = zeros(ix.n, nl);
R.Pd = zeros(ix.n, nl);
R.Ppp = zeros(2, 2, nl);
R = log_at(R, 1, x, P, kind);
t_f = 0;
for k = 1:nk
    zg = [];
    if ~isnan(D.gnss(1, k))
        zg = D.gnss(:, k);
    end
    t0 = tic;
    if strcmp(kind, 'iekf')
        [x, P] = wpr_iekf_step(x, P, D.gyro(:, k), D.am(:, k), zg, em);
    else
        [x, P] = wpg_step(x, P, D.gyro(:, k), D.am(:, k), zg, em, opt);
        if anchor && k == D.k_loss
            % anchor a = the mean-wind estimate at t_loss, with its covariance
            J = [eye(ix.n); zeros(2, ix.n)];
            J(24:25, ix.wbar) = eye(2);
            x = J*x;
            P = J*P*J.';
        end
    end
    t_f = t_f + toc(t0);
    if mod(k, D.n_log) == 0
        R = log_at(R, k/D.n_log + 1, x, P, kind);
    end
end
R.time = t_f;
end

function R = log_at(R, j, x, P, kind)
if strcmp(kind, 'iekf')
    P = wpr_iekf_cov(x, P);
end
R.x(:, j) = x(1:23);
R.Pd(:, j) = diag(P(1:23, 1:23));
R.Ppp(:, :, j) = P(1:2, 1:2);
end
