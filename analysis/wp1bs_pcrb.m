function r = wp1bs_pcrb(lin, nom, b, opt, imu, uwb)
%WP1BS_PCRB Posterior CRB with sourced IMU bias models and optional UWB ranging.
%   r = WP1BS_PCRB(lin, nom, b, opt, imu, uwb). As BND_PCRB (same measurements,
%   reset at t_loss, Van Loan discretisation with BND_EXPM), with:
%   - imu (one element of WP1BS_PARAMS(p).imu): white gyro and accelerometer
%     noise, random walk of the constant (turn-on) biases b_g, b_a (q_bg, q_ba),
%     and two more 3-axis states, Gauss-Markov gyro and accelerometer biases
%     b_gm, b_am (dot = -x/tau + white of PSD *_gm_q, std *_gm_sig0 at t = 0) that
%     act exactly as b_g, b_a (columns of A and H copied). Turn-on bias std
%     sig0_bg, sig0_ba. This is the RotorS / PX4 SITL bias model (constant turn-on
%     bias plus a Gauss-Markov bias from zero); with *_gm_q = *_gm_sig0 = 0 the extra
%     states stay zero and the result equals BND_PCRB.
%   - uwb ([] or struct): ranges to a ground anchor uwb.a (NED) after t_loss,
%     every uwb.every grid steps, std uwb.sigma, only while the slant range is at
%     most uwb.rmax; H = (p - a)'/|p - a| on the position.
%   Returns the fields of BND_PCRB used by BND_SUMMARY and WP1B_SERIES (t, P_tilt,
%   P_ph, k_loss, P_diag of the 32 WP1 states) and r.n_uwb (ranges used).
if nargin < 6
    uwb = [];
end
I = bnd_index();
N = numel(lin.t);
n0 = I.ne;
n = n0 + 6;
ig = n0 + (1:3);
ia = n0 + (4:6);
bi = b;
bi.gyro_density = imu.gyro_density;
bi.acc_density = sqrt(imu.acc_noise^2 + b.acc_model_sigma2_dt);
bi.q_bg = imu.q_bg;
bi.q_ba = imu.q_ba;
bi.sig0.bg = imu.sig0_bg;
bi.sig0.ba = imu.sig0_ba(:);
[Qc0, P00] = bnd_qc(bi, opt);
Qc = [Qc0; imu.bg_gm_q*ones(3, 1); imu.ba_gm_q*ones(3, 1)];
P = blkdiag(P00, imu.bg_gm_sig0^2*eye(3), imu.ba_gm_sig0^2*eye(3));
wd = I.e.wd;
r.t = lin.t;
r.P_diag = zeros(n0, N);
r.P_tilt = zeros(2, 2, N);
r.P_ph = zeros(2, 2, N);
k_loss = find(lin.t >= b.t_loss - 1e-9, 1, 'first');
r.k_loss = k_loss;
r.n_uwb = 0;
Ra.acc = bi.acc_density^2/b.dt*ones(3, 1);
Ra.mag = b.mag_density^2/b.dt*ones(3, 1);
Ra.baro = b.baro_density^2/b.dt;
Ra.gnss = [b.gnss_white^2; b.gnss_white^2; b.gnss_white_v^2];
if ~isempty(opt.uplink)
    Ra.uplink = (opt.uplink^2 + b.uplink_extra^2 + opt.uplink_extra_var)*ones(2, 1);
end
for k = 1:N
    if k == k_loss
        P = reset_loss(P, bi, opt, I);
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
    H0 = lin.H(rows, :, k);
    H = [H0, H0(:, I.e.bg), H0(:, I.e.ba)];
    if ~isempty(uwb) && k >= k_loss && mod(k - k_loss, uwb.every) == 0
        d = lin.x(I.x.p, k) - uwb.a(:);
        rng = sqrt(d.'*d);
        if rng <= uwb.rmax
            hr = zeros(1, n);
            hr(I.e.p) = d.'/rng;
            H = [H; hr]; %#ok<AGROW>
            Rk = [Rk; uwb.sigma^2]; %#ok<AGROW>
            r.n_uwb = r.n_uwb + 1;
        end
    end
    S = H*P*H.' + diag(Rk);
    K = (P*H.')/S;
    IKH = eye(n) - K*H;
    P = IKH*P*IKH.' + K*diag(Rk)*K.';
    P = 0.5*(P + P.');
    r.P_diag(:, k) = diag(P(1:n0, 1:n0));
    r.P_tilt(:, :, k) = P(I.e.th(1:2), I.e.th(1:2));
    r.P_ph(:, :, k) = P(I.e.p(1:2), I.e.p(1:2));
    if k == N
        break;
    end
    A0 = lin.A(:, :, k);
    A0(wd, wd) = -eye(3)/opt.tau_wd;
    A = zeros(n);
    A(1:n0, 1:n0) = A0;
    A(1:n0, ig) = A0(:, I.e.bg);
    A(1:n0, ia) = A0(:, I.e.ba);
    A(ig, ig) = -eye(3)/imu.bg_gm_tau;
    A(ia, ia) = -eye(3)/imu.ba_gm_tau;
    dt = lin.t(k + 1) - lin.t(k);
    E = bnd_expm([-A, diag(Qc); zeros(n), A.']*dt);
    Phi = E(n + 1:end, n + 1:end).';
    Qd = Phi*E(1:n, n + 1:end);
    P = Phi*P*Phi.' + 0.5*(Qd + Qd.');
end
end

function P = reset_loss(P, b, opt, I)
% As BND_PCRB at t_loss: wd and b_m back to their prior unless kept, then W3.
[~, P0] = bnd_qc(b, opt);
n = size(P, 1);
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
    H = zeros(2, n);
    H(1, I.e.wd(1)) = 1;
    H(2, I.e.wd(2)) = 1;
    S = H*P*H.' + opt.wd_prior^2*eye(2);
    K = (P*H.')/S;
    IKH = eye(n) - K*H;
    P = IKH*P*IKH.' + opt.wd_prior^2*(K*K.');
    P = 0.5*(P + P.');
end
end
