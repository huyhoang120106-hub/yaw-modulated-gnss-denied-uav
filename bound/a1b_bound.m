function B = a1b_bound(P, reset, Ws, Np, seed)
%A1B_BOUND PCRB and optimal-filter escape distances of stage A1b (A1b_criteria.md).
%   B = A1B_BOUND(P, reset, Ws, Np, seed): pre-loss steady state (P.T_pre s of straight flight
%   with GNSS every P.gnss_every steps), then GNSS off for P.T_post s. reset: state indices
%   given zero covariance at t_loss (the O3 version), [] for the E0 version. Monte Carlo of
%   the optimal filter's error (Np paths, RAND_STREAM(seed)), first 1 Hz sample with
%   |e_p| > W/2 for each W in Ws. Returns B.t (1 Hz), B.Ppp (2x2xnt), B.T (numel(Ws) x Np,
%   escape times, P.T_post = censored), B.Tmed, B.Lmed = P.v_ground * B.Tmed.
Mpre = a1b_model(P, false);
Mpost = a1b_model(P, true);
n = Mpre.n;
X = a1c_prior(P);
kpre = round(P.T_pre/P.dt);
for k = 1:kpre
    X = Mpre.Phi*X*Mpre.Phi.' + Mpre.Qd;
    X = upd(X, Mpre.Ha, Mpre.Ra);
    if mod(k, P.gnss_every) == 0
        X = upd(X, Mpre.Hg, Mpre.Rg);
    end
end
if ~isempty(reset)
    X(reset, :) = 0;
    X(:, reset) = 0;
end
kpost = round(P.T_post/P.dt);
n1 = round(1/P.dt);
rs = rand_stream(seed);
E = sqrtm_psd(X)*stream_randn(rs, n, Np);
Lq = sqrtm_psd(Mpost.Qd);
La = sqrtm_psd(Mpost.Ra);
T = P.T_post*ones(numel(Ws), Np);
nt = floor(kpost/n1);
B.t = (1:nt);
B.Ppp = zeros(2, 2, nt);
for k = 1:kpost
    X = Mpost.Phi*X*Mpost.Phi.' + Mpost.Qd;
    S = Mpost.Ha*X*Mpost.Ha.' + Mpost.Ra;
    K = X*Mpost.Ha.'/S;
    X = (eye(n) - K*Mpost.Ha)*X*(eye(n) - K*Mpost.Ha).' + K*Mpost.Ra*K.';
    E = Mpost.Phi*E + Lq*stream_randn(rs, n, Np);
    E = (eye(n) - K*Mpost.Ha)*E - K*(La*stream_randn(rs, 2, Np));
    if mod(k, n1) == 0
        j = k/n1;
        B.Ppp(:, :, j) = X(1:2, 1:2);
        e = sqrt(sum(E(1:2, :).^2, 1));
        for iW = 1:numel(Ws)
            hit = e > Ws(iW)/2 & T(iW, :) == P.T_post;
            T(iW, hit) = j;
        end
    end
end
B.T = T;
B.Tmed = median(T, 2);
B.Lmed = P.v_ground*B.Tmed;
end

function X = upd(X, H, R)
S = H*X*H.' + R;
K = X*H.'/S;
I = eye(size(X, 1));
X = (I - K*H)*X*(I - K*H).' + K*R*K.';
X = (X + X.')/2;
end

function S = sqrtm_psd(X)
[U, D] = eig((X + X.')/2);
S = U*diag(sqrt(max(diag(D), 0)));
end
