function B = a1c_eval(Pt, Pf, consider, Ws, Np, seed)
%A1C_EVAL True error of a linear filter designed on Pf when the truth follows Pt (stage A1c).
%   B = A1C_EVAL(Pt, Pf, consider, Ws, Np, seed): truth model A1B_MODEL(Pt), filter model
%   A1B_MODEL(Pf) (same states and measurements; the gust statistics may differ), filter
%   gains from the filter's own covariance with the rows in consider set to zero (Schmidt).
%   The joint covariance of (truth x, error e = x_hat - x) is propagated exactly; Monte Carlo
%   of (x, e) paths (Np, RAND_STREAM(seed)). Pre-loss with GNSS (P.T_pre), then GNSS off
%   (P.T_post). Returns B.Ppp (2x2 per s, true error), B.T, B.Tmed, B.Lmed as A1B_BOUND.
Tpre = a1b_model(Pt, false);
Tpo = a1b_model(Pt, true);
Fpre = a1b_model(Pf, false);
Fpo = a1b_model(Pf, true);
n = Tpre.n;
I = eye(n);
X0 = a1c_prior(Pt);
Z = [X0, -X0; -X0, X0];             % filter starts at 0: e = -x
Pfil = a1c_prior(Pf);
kpre = round(Pt.T_pre/Pt.dt);
for k = 1:kpre
    [Z, Pfil] = pred(Z, Pfil, Tpre, Fpre, n);
    [Z, Pfil] = updt(Z, Pfil, Fpre.Ha, Tpre.Ra, Fpre.Ra, consider, n, I);
    if mod(k, Pt.gnss_every) == 0
        [Z, Pfil] = updt(Z, Pfil, Fpre.Hg, Tpre.Rg, Fpre.Rg, consider, n, I);
    end
end
kpost = round(Pt.T_post/Pt.dt);
n1 = round(1/Pt.dt);
rs = rand_stream(seed);
S = sqrtm_psd(Z)*stream_randn(rs, 2*n, Np);
x = S(1:n, :);
e = S(n + 1:end, :);
Lq = sqrtm_psd(Tpo.Qd);
La = sqrtm_psd(Tpo.Ra);
T = Pt.T_post*ones(numel(Ws), Np);
nt = floor(kpost/n1);
B.Ppp = zeros(2, 2, nt);
for k = 1:kpost
    [Z, Pfil] = pred(Z, Pfil, Tpo, Fpo, n);
    K = gain(Pfil, Fpo.Ha, Fpo.Ra, consider);
    [Z, Pfil] = updt(Z, Pfil, Fpo.Ha, Tpo.Ra, Fpo.Ra, consider, n, I, K);
    w = Lq*stream_randn(rs, n, Np);
    e = Fpo.Phi*e + (Fpo.Phi - Tpo.Phi)*x - w;
    x = Tpo.Phi*x + w;
    e = (I - K*Fpo.Ha)*e + K*(La*stream_randn(rs, 2, Np));
    if mod(k, n1) == 0
        j = k/n1;
        B.Ppp(:, :, j) = Z(n + 1:n + 2, n + 1:n + 2);
        r = sqrt(sum(e(1:2, :).^2, 1));
        for iW = 1:numel(Ws)
            hit = r > Ws(iW)/2 & T(iW, :) == Pt.T_post;
            T(iW, hit) = j;
        end
    end
end
B.T = T;
B.Tmed = median(T, 2);
B.Lmed = Pt.v_ground*B.Tmed;
end

function [Z, Pfil] = pred(Z, Pfil, Mt, Mf, n)
A = [Mt.Phi, zeros(n); Mf.Phi - Mt.Phi, Mf.Phi];
G = [eye(n); -eye(n)];
Z = A*Z*A.' + G*Mt.Qd*G.';
Pfil = Mf.Phi*Pfil*Mf.Phi.' + Mf.Qd;
end

function K = gain(Pfil, H, R, consider)
K = Pfil*H.'/(H*Pfil*H.' + R);
K(consider, :) = 0;
end

function [Z, Pfil] = updt(Z, Pfil, H, Rt, Rf, consider, n, I, K)
if nargin < 9
    K = gain(Pfil, H, Rf, consider);
end
U = blkdiag(eye(n), I - K*H);
Kz = [zeros(n, size(K, 2)); K];
Z = U*Z*U.' + Kz*Rt*Kz.';
Z = (Z + Z.')/2;
Pfil = (I - K*H)*Pfil*(I - K*H).' + K*Rf*K.';
Pfil = (Pfil + Pfil.')/2;
end

function S = sqrtm_psd(X)
[U, D] = eig((X + X.')/2);
S = U*diag(sqrt(max(diag(D), 0)));
end
