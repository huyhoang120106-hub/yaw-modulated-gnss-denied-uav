function [x, P, dc] = wpc_step(x, P, gyro, z_am, z_gnss, em, opt)
%WPC_STEP One step of the WP-C ablation estimators (A1-A4), 23 states (WPR_INDEX).
%   [x, P, dc] = WPC_STEP(x, P, gyro, z_am, z_gnss, em, opt). E0's model
%   (WPR_EKF_STEP) with the options:
%     opt.no_c      the cross-axis states c are held at 0 with zero covariance
%                   (WPC_INIT); the unmodelled c r term enters as tilt process
%                   noise of PSD opt.qc r^2 per axis, r = gyro z - b_gz estimate
%     opt.consider  state indices with zero gain (A2-A4: kd)
%     opt.gust_avg  the G1 accelerometer model (WPG_DRAG_UT), as WPG_STEP
%     opt.oc        [] or the analytic null space at the start and end of the
%                   step, {N0, N1} (23 x 4 each, WPC_NULL): Phi and H replaced by
%                   their minimum-norm corrections with Phi N0 = N1 and H N1 = 0
%     opt.tilt      (optional, WP-T2 Ct) true: the tilt process noise opt.qc r^2
%                   is added also when c is estimated (opt.no_c false)
%     opt.dryden    (optional, WP-C2 H2) [L_u, V_min]: the filter's gust time
%                   constant is L_u/max(|vr|, V_min) at the current estimate
%                   (decay, Jacobian and process noise of the gust follow it)
%   dc = [max |Phi* - Phi|, max |H* - H|] (zero without opt.oc).
ix = wpr_index();
n = numel(x);
dc = [0 0];
if isfield(opt, 'dryden') && ~isempty(opt.dryden)
    R0 = rot2d(x(ix.psi));
    vr = R0.'*(x(ix.v) - x(ix.wbar) - x(ix.wg));
    em.gust_tau = opt.dryden(1)/max(sqrt(vr.'*vr), opt.dryden(2));
    [em.gust_a, s_g] = gauss_markov_coeffs(em.dt, em.gust_tau, em.gust_sigma);
    em.Qd(ix.wg, ix.wg) = s_g^2*eye(2);
end
Phi = wpr_jac(x, gyro, em);
if ~isempty(opt.oc)
    N0 = opt.oc{1};
    N1 = opt.oc{2};
    D = (Phi*N0 - N1)*((N0.'*N0)\N0.');
    dc(1) = max(abs(D(:)));
    Phi = Phi - D;
end
x = wpr_fx(x, gyro, em);
Q = em.Qd;
if opt.no_c || (isfield(opt, 'tilt') && opt.tilt)
    r = gyro(3) - x(ix.bg(3));
    Q(ix.th, ix.th) = Q(ix.th, ix.th) + opt.qc*r^2*em.dt*eye(2);
end
P = Phi*P*Phi.' + Q;
P = (P + P.')/2;
[h, H, Rm] = wpr_meas(x, em, 'accmag');
if opt.gust_avg
    R = rot2d(x(ix.psi));
    vr = R.'*(x(ix.v) - x(ix.wbar) - x(ix.wg));
    dm = em.drag;
    dm.D2 = em.drag.D2*diag(x(ix.kd));
    [fbar, Rg] = wpg_drag_ut(vr, R.'*P(ix.wg, ix.wg)*R, dm);
    h(1:2) = fbar/em.m + x(ix.ba);
    Rm(1:2, 1:2) = Rm(1:2, 1:2) + Rg/em.m^2;
end
if ~isempty(opt.oc)
    N1 = opt.oc{2};
    DH = H*N1*((N1.'*N1)\N1.');
    dc(2) = max(abs(DH(:)));
    H = H - DH;
end
r = z_am - h;
r(3) = wrap_pi(r(3));
[x, P] = update(x, P, r, H, Rm, opt.consider);
if ~isempty(z_gnss)
    [h, H, Rm] = wpr_meas(x, em, 'gnss');
    [x, P] = update(x, P, z_gnss - h, H, Rm, opt.consider);
end
end

function [x, P] = update(x, P, r, H, Rm, consider)
PHt = P*H.';
K = PHt/(H*PHt + Rm);
K(consider, :) = 0;
x = x + K*r;
IKH = eye(numel(x)) - K*H;
P = IKH*P*IKH.' + K*Rm*K.';
P = (P + P.')/2;
end
