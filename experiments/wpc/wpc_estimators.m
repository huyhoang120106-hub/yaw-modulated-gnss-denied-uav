function E = wpc_estimators(D, p, w, c)
%WPC_ESTIMATORS Ablation A1-A3 and their OC variants on the recorded data of one run.
%   E = WPC_ESTIMATORS(D, p, w, c), D = WPR_SIMULATE(p, w, seed), c = WPC_PARAMS.
%   Definitions in analysis/decision_criterion_wpc.md (WPC_STEP):
%     A1  no c states (held at 0, zero covariance), c r as tilt noise c.qc r^2
%     A2  A1 + kd consider (calibration prior)
%     A3  A2 + G1 drag model
%     A1oc, A2oc, A3oc  the same with the OC correction from t_loss (WPC_NULL)
%   E.(name): x, Pd (23 x nl), Ppp (2 x 2 x nl), time [s], dc (max corrections).
%   The estimators read the sensor data only.
ix = wpr_index();
base = struct('no_c', true, 'qc', c.qc, 'consider', [], 'gust_avg', false, 'oc', []);
o = struct();
o.A1 = base;
o.A2 = base;
o.A2.consider = ix.kd;
o.A3 = o.A2;
o.A3.gust_avg = true;
for i = 1:numel(c.names)
    nm = c.names{i};
    oc = numel(nm) > 2;
    E.(nm) = run_one(D, w, o.(nm(1:2)), oc);
end
end

function R = run_one(D, w, opt, oc)
em = D.em;
ix = wpr_index();
nk = D.nk;
nl = numel(D.t);
dt = em.dt;
[x, P] = wpr_init(D.z0{1}, D.z0{2}, D.z0{3}, em);
P(ix.c, :) = 0;
P(:, ix.c) = 0;
R.x = zeros(ix.n, nl);
R.Pd = zeros(ix.n, nl);
R.Ppp = zeros(2, 2, nl);
R.x(:, 1) = x;
R.Pd(:, 1) = diag(P);
R.Ppp(:, :, 1) = P(ix.p, ix.p);
R.dc = [0 0];
t_f = 0;
for k = 1:nk
    zg = [];
    if ~isnan(D.gnss(1, k))
        zg = D.gnss(:, k);
    end
    opt.oc = [];
    if oc && k > D.k_loss
        opt.oc = {wpc_null((k - 1 - D.k_loss)*dt), wpc_null((k - D.k_loss)*dt)};
    end
    t0 = tic;
    [x, P, dc] = wpc_step(x, P, D.gyro(:, k), D.am(:, k), zg, em, opt);
    t_f = t_f + toc(t0);
    R.dc = max(R.dc, dc);
    if mod(k, D.n_log) == 0
        j = k/D.n_log + 1;
        R.x(:, j) = x;
        R.Pd(:, j) = diag(P);
        R.Ppp(:, :, j) = P(ix.p, ix.p);
    end
end
R.time = t_f;
end
