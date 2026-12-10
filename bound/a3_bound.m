function B = a3_bound(P, Ws, Np, seed)
%A3_BOUND PCRB-3D and optimal-filter first-passage distances (stage B3b; 3D form of A1B_BOUND).
%   B = A3_BOUND(P, Ws, Np, seed): pre-loss steady state (P.T_pre s, accelerometer, heading,
%   barometer every step, GNSS every P.gnss_every), then GNSS off for P.T_post s (accelerometer,
%   heading, barometer). Monte Carlo of the optimal filter's error (Np paths, RAND_STREAM(seed));
%   first 1 Hz sample with horizontal |e_p| > W/2. Returns B.T (numel(Ws) x Np), B.Tmed,
%   B.Lmed = P.v_ground B.Tmed, B.Ppp (3x3 per s), B.X_loss (covariance at t_loss).
M = a3_model(P, false);
Mq = a3_model(P, true);
n = M.n;
X = P.P0;
Ho = [M.Ha; M.Hh; M.Hb];
Ro = blkdiag(M.Ra, M.Rh, M.Rb);
Hp = [Ho; M.Hg];
Rp = blkdiag(Ro, M.Rg);
for k = 1:round(P.T_pre/P.dt)
    X = M.Phi*X*M.Phi.' + M.Qd;
    if mod(k, P.gnss_every) == 0
        X = upd(X, Hp, Rp);
    else
        X = upd(X, Ho, Ro);
    end
end
B.X_loss = X;
kpost = round(P.T_post/P.dt);
n1 = round(1/P.dt);
rs = rand_stream(seed);
E = sqrtm_psd(X)*stream_randn(rs, n, Np);
M = Mq;                                 % post-loss model (thermal ramp)
Lq = sqrtm_psd(M.Qd);
Lr = sqrtm_psd(Ro);
nm = size(Ho, 1);
T = P.T_post*ones(numel(Ws), Np);
nt = floor(kpost/n1);
B.Ppp = zeros(3, 3, nt);
I = eye(n);
for k = 1:kpost
    X = M.Phi*X*M.Phi.' + M.Qd;
    K = X*Ho.'/(Ho*X*Ho.' + Ro);
    X = (I - K*Ho)*X*(I - K*Ho).' + K*Ro*K.';
    E = M.Phi*E + Lq*stream_randn(rs, n, Np);
    E = (I - K*Ho)*E - K*(Lr*stream_randn(rs, nm, Np));
    if mod(k, n1) == 0
        j = k/n1;
        B.Ppp(:, :, j) = X(1:3, 1:3);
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
K = X*H.'/(H*X*H.' + R);
I = eye(size(X, 1));
X = (I - K*H)*X*(I - K*H).' + K*R*K.';
X = (X + X.')/2;
end

function S = sqrtm_psd(X)
[U, D] = eig((X + X.')/2);
S = U*diag(sqrt(max(diag(D), 0)));
end
