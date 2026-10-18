function res = observability_information(P, policy, T_end, dt)
%OBSERVABILITY_INFORMATION Observability and covariance analysis along a flight.
%   res = OBSERVABILITY_INFORMATION(P, policy, T_end, dt) linearises the ESKF
%   along the nominal flight of NOMINAL_TRAJECTORY (yaw policy, mean wind,
%   flow available throughout) and computes two things:
%
%   1. Noise-free observability: the Fisher information of the initial error
%      state (the noise-weighted discrete observability Gramian)
%          G = sum_k Phi_k' H_k' Rm^-1 H_k Phi_k ,   Phi_{k+1} = F_k Phi_k .
%      res.eig are the ascending eigenvalues of D*G*D, D = diag(P.est.sig0),
%      without the horizontal position (no sensor observes it). A zero
%      eigenvalue is an unobservable direction; a small one is weakly
%      observable. res.lambda_min is the smallest.
%
%   2. Covariance analysis: the ESKF Riccati recursion along the same flight
%      with the filter's process noise (wind random walk, bias random walks,
%      IMU noise). Weakly observable directions are lost to the process noise
%      here, which is what a real filter experiences.
%          res.t, res.sigma_hist   1-sigma of every error state over time
%          res.sigma               1-sigma at T_end
%          res.sig_ba, res.sig_w   horizontal accelerometer bias [m/s^2] and
%                                  wind [m/s] 1-sigma at T_end (RMS of x, y)
%          res.sig_tilt            roll/pitch 1-sigma at T_end [rad]

if nargin < 4
    dt = 0.05;
end
rates = [P.flow.rate, P.alt.rate, P.mag.rate, P.est.drag_rate];
if dt > 1/max(rates) + 1e-12
    error('observability_information:dt', 'dt must not exceed the fastest sensor period.');
end

nom = nominal_trajectory(P, policy, T_end, dt);
ix = eskf_index();
n = ix.n;
N = numel(nom.t);

R_flow = P.flow.noise^2*eye(2);
R_alt = P.alt.noise^2;
R_mag = P.mag.noise^2;
R_drag = (P.imu.acc_noise^2/P.sim.dt + P.est.drag_model_noise^2)*eye(2);
ev = round(1./(rates*dt));

% Filter prior and process noise at step dt (same model as ESKF_INIT).
Pd = P;
Pd.sim.dt = dt;
est = eskf_init(Pd, struct('p', zeros(3, 1), 'v', zeros(3, 1), 'R', eye(3)));
Pk = est.P;
Qd = est.Qd;
sig0 = sqrt(diag(est.P));

G = zeros(n);
Phi = eye(n);
res.t = nom.t;
res.sigma_hist = zeros(n, N);
for k = 1:N
    x = nom.x(k);
    Hs = {};
    Rs = {};
    if mod(k-1, ev(1)) == 0
        [~, Hs{end+1}] = meas_flow(x);
        Rs{end+1} = R_flow;
    end
    if mod(k-1, ev(2)) == 0
        [~, Hs{end+1}] = meas_alt(x);
        Rs{end+1} = R_alt;
    end
    if mod(k-1, ev(3)) == 0
        [~, Hs{end+1}] = meas_heading(x);
        Rs{end+1} = R_mag;
    end
    if mod(k-1, ev(4)) == 0
        [~, Hs{end+1}] = meas_drag(x, P.est.drag);
        Rs{end+1} = R_drag;
    end
    for j = 1:numel(Hs)
        H = Hs{j};
        HP = H*Phi;
        G = G + HP'*(Rs{j}\HP);
        S = H*Pk*H' + Rs{j};
        Pk = Pk - (Pk*H')*(S\(H*Pk));
        Pk = 0.5*(Pk + Pk');
    end
    res.sigma_hist(:, k) = sqrt(max(diag(Pk), 0));
    if k < N
        F = eskf_transition(x, nom.omega_m(:, k), nom.acc_m(:, k), dt);
        Phi = F*Phi;
        Pk = F*Pk*F' + Qd;
    end
end

res.sigma = res.sigma_hist(:, end);
res.sig_ba = sqrt(mean(res.sigma(ix.ba(1:2)).^2));
res.sig_w = sqrt(mean(res.sigma(ix.w).^2));
res.sig_tilt = sqrt(mean(res.sigma(ix.th(1:2)).^2));

G = 0.5*(G + G');
keep = setdiff(1:n, ix.p(1:2));
Dn = diag(sig0(keep));
Gn = Dn*G(keep, keep)*Dn;
res.eig = sort(eig(0.5*(Gn + Gn')));
res.lambda_min = res.eig(1);
end
