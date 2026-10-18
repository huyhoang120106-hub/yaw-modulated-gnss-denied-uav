function r = bnd_pcrb(lin, nom, b, opt)
%BND_PCRB Posterior CRB of a WP1 case: covariance of the linearised consistent filter.
%   r = BND_PCRB(lin, nom, b, opt), lin from BND_LINEARIZE, nom from BND_NOMINAL,
%   opt (BND_OPT gives the baseline):
%     dwdt, tau_wd  wind rate: Gauss-Markov, stationary std dwdt per axis [m/s^2],
%                   time constant tau_wd [s]
%     baro          barometer on (whole flight)
%     mag_acc       heading accuracy of the magnetometer error b_m [rad]: per-axis
%                   std mag_acc cos(dip), so the horizontal field error turns
%                   the heading by mag_acc (1 sigma)
%     mag_cal       keep the GNSS-phase information on b_m at t_loss (M5)
%     keep_wd       keep the GNSS-phase information on wd at t_loss (W1)
%     uplink        [] or the ground-station wind accuracy [m/s] (W2, after t_loss);
%                   per-sample noise uplink^2 + b.uplink_extra^2 + opt.uplink_extra_var
%     wd_prior      [] or the std of a wind-rate prior fused at t_loss (W3) [m/s^2]
%     closed_loop   store the error map from t_loss (for E)
%   Recursion on the grid of lin: at each point the measurements (accelerometer and
%   magnetometer every step; barometer if on; GNSS every b.gnss_every steps before
%   t_loss; uplink every b.uplink_every steps from t_loss), then the Van Loan (BND_EXPM)
%   discretisation of A with the white process noise of BND_QC to the next point.
%   At t_loss, before the update: wd and b_m are reset to their prior (zero
%   cross-covariance) unless kept, then the W3 prior is fused.
%   Returns r.t, r.P_diag (32 x N), r.P_tilt (2 x 2 x N, tilt_N, tilt_E),
%   r.P_ph (2 x 2 x N, horizontal position), r.k_loss, r.P_loss (32 x 32, at
%   t_loss after the reset, before the update) and, if closed_loop,
%   r.M (32 x 32 x N): the error at k is M(:,:,k) times the error at t_loss
%   just after the reset (zero for k before t_loss).
I = bnd_index();
N = numel(lin.t);
n = I.ne;
[Qc, P] = bnd_qc(b, opt);
A_all = lin.A;
wd = I.e.wd;
r.t = lin.t;
r.P_diag = zeros(n, N);
r.P_tilt = zeros(2, 2, N);
r.P_ph = zeros(2, 2, N);
k_loss = find(lin.t >= b.t_loss - 1e-9, 1, 'first');
r.k_loss = k_loss;
if opt.closed_loop
    r.M = zeros(n, n, N);
    M = eye(n);
end
Ra.acc = b.acc_density^2/b.dt*ones(3, 1);
Ra.mag = b.mag_density^2/b.dt*ones(3, 1);
Ra.baro = b.baro_density^2/b.dt;
Ra.gnss = [b.gnss_white^2; b.gnss_white^2; b.gnss_white_v^2];
if ~isempty(opt.uplink)
    Ra.uplink = (opt.uplink^2 + b.uplink_extra^2 + opt.uplink_extra_var)*ones(2, 1);
end
for k = 1:N
    tk = lin.t(k);
    if k == k_loss
        P = bnd_reset(P, b, opt, I);
        r.P_loss = P;
        if opt.closed_loop
            M = eye(n);
        end
    end
    rows = [lin.rows.acc, lin.rows.mag];
    Rk = [Ra.acc; Ra.mag];
    if opt.baro
        rows = [rows, lin.rows.baro];
        Rk = [Rk; Ra.baro];
    end
    if k < k_loss && mod(k - 1, b.gnss_every) == 0
        rows = [rows, lin.rows.gnss];
        Rk = [Rk; Ra.gnss];
    end
    if k >= k_loss && ~isempty(opt.uplink) && mod(k - k_loss, b.uplink_every) == 0
        rows = [rows, lin.rows.uplink];
        Rk = [Rk; Ra.uplink];
    end
    H = lin.H(rows, :, k);
    S = H*P*H.' + diag(Rk);
    K = (P*H.')/S;
    IKH = eye(n) - K*H;
    P = IKH*P*IKH.' + K*diag(Rk)*K.';
    P = 0.5*(P + P.');
    r.P_diag(:, k) = diag(P);
    r.P_tilt(:, :, k) = P(I.e.th(1:2), I.e.th(1:2));
    r.P_ph(:, :, k) = P(I.e.p(1:2), I.e.p(1:2));
    if opt.closed_loop && k >= k_loss
        M = IKH*M;
        r.M(:, :, k) = M;
    end
    if k == N
        break;
    end
    A = A_all(:, :, k);
    A(wd, wd) = -eye(3)/opt.tau_wd;
    dt = lin.t(k + 1) - tk;
    E = bnd_expm([-A, diag(Qc); zeros(n), A.']*dt);
    Phi = E(n + 1:end, n + 1:end).';
    Qd = Phi*E(1:n, n + 1:end);
    P = Phi*P*Phi.' + 0.5*(Qd + Qd.');
    if opt.closed_loop && k >= k_loss
        M = Phi*M;
    end
end
end

function P = bnd_reset(P, b, opt, I)
% Reset at t_loss of the states the outage filter does not keep, then W3.
[~, P0] = bnd_qc(b, opt);
idx = [];
if ~opt.keep_wd
    idx = [idx, I.e.wd];
end
if ~opt.mag_cal
    idx = [idx, I.e.bm];
end
P(idx, :) = 0;
P(:, idx) = 0;
P(idx, idx) = P0(idx, idx);
if ~isempty(opt.wd_prior)
    H = zeros(2, I.ne);
    H(1, I.e.wd(1)) = 1;
    H(2, I.e.wd(2)) = 1;
    S = H*P*H.' + opt.wd_prior^2*eye(2);
    K = (P*H.')/S;
    IKH = eye(I.ne) - K*H;
    P = IKH*P*IKH.' + opt.wd_prior^2*(K*K.');
    P = 0.5*(P + P.');
end
end
