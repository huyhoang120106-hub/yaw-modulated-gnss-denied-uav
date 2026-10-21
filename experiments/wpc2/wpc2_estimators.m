function E = wpc2_estimators(D, p, w, c2, names)
%WPC2_ESTIMATORS WP-C2 estimator variants on the recorded data of one run.
%   E = WPC2_ESTIMATORS(D, p, w, c2, names), names from: 'A1', 'H2', 'H4a', 'H4b',
%   'H5', or a '+'-joined combination of A1 changes ('H2+H5', 'H4b+H2', ...).
%   Definitions in analysis/decision_criterion_wpc2.md:
%     A1   WP-C A1 (c held, tilt noise c.qc r^2)
%     H2   filter gust tau = L_u/max(|vr|, V_min) (WPC_STEP opt.dryden)
%     H4a  no added tilt noise (qc = 0)
%     H4b  unscented filter on A1's model (WPR_UKF_STEP, c held, tilt noise added)
%     H5   s and kd also held (consider parameters)
%     Ct   (WP-T2) c estimated as in E0, with A1's tilt noise (WPC_STEP opt.tilt)
%     E0r  (WP-T2) c estimated, no tilt noise: E0 replayed (= the in-loop E0)
%     A1h  (WP-T3) A1 with the tilt noise off up to t_loss (steps k <= k_loss), on after
%   E.(name): x, Pd (23 x nl), Ppp (2 x 2 x nl), time. Reads the sensor data only.
ix = wpr_index();
for i = 1:numel(names)
    nm = names{i};
    opt = struct('no_c', true, 'qc', c2.c.qc, 'consider', [], 'gust_avg', false, 'oc', [], 'dryden', []);
    ukf = false;
    parts = strsplit(nm, '+');
    for j = 1:numel(parts)
        switch parts{j}
            case 'A1'
            case 'H2'
                opt.dryden = c2.dryden;
            case 'H4a'
                opt.qc = 0;
            case 'H4b'
                ukf = true;
            case 'H5'
                opt.consider = [ix.s, ix.kd];
            case 'Ct'
                opt.no_c = false;
                opt.tilt = true;
            case 'E0r'
                opt.no_c = false;
                opt.qc = 0;
            case 'A1h'
                opt.tilt_after_loss = true;
            otherwise
                error('wpc2_estimators:name', 'Unknown variant ''%s''.', parts{j});
        end
    end
    E.(strrep(nm, '+', '_')) = run_one(D, w, opt, ukf);
end
end

function R = run_one(D, w, opt, ukf)
em = D.em;
ix = wpr_index();
nk = D.nk;
nl = numel(D.t);
[x, P] = wpr_init(D.z0{1}, D.z0{2}, D.z0{3}, em);
if opt.no_c
    P(ix.c, :) = 0;
    P(:, ix.c) = 0;
end
R.x = zeros(ix.n, nl);
R.Pd = zeros(ix.n, nl);
R.Ppp = zeros(2, 2, nl);
R.x(:, 1) = x;
R.Pd(:, 1) = diag(P);
R.Ppp(:, :, 1) = P(ix.p, ix.p);
t_f = 0;
for k = 1:nk
    zg = [];
    if ~isnan(D.gnss(1, k))
        zg = D.gnss(:, k);
    end
    o = opt;
    if isfield(opt, 'tilt_after_loss') && opt.tilt_after_loss && k <= D.k_loss
        o.qc = 0;
    end
    t0 = tic;
    if ukf
        emq = em;
        r = D.gyro(3, k) - x(ix.bg(3));
        emq.Qd(ix.th, ix.th) = emq.Qd(ix.th, ix.th) + opt.qc*r^2*em.dt*eye(2);
        [x, P] = wpr_ukf_step(x, P, D.gyro(:, k), D.am(:, k), zg, emq, w.ukf);
    else
        [x, P] = wpc_step(x, P, D.gyro(:, k), D.am(:, k), zg, em, o);
    end
    t_f = t_f + toc(t0);
    if mod(k, D.n_log) == 0
        j = k/D.n_log + 1;
        R.x(:, j) = x;
        R.Pd(:, j) = diag(P);
        R.Ppp(:, :, j) = P(ix.p, ix.p);
    end
end
R.time = t_f;
end
