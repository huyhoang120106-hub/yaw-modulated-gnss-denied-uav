function G = obsk_gramian(lin, b, t0, t1)
%OBSK_GRAMIAN Structural (noise-free) information of an OBS-K window [t0, t1] with GNSS on.
%   G = OBSK_GRAMIAN(lin, b, t0, t1), lin from BND_LINEARIZE. Sensors: accelerometer and
%   magnetometer every step, GNSS (white part) every b.gnss_every steps. No process noise, no prior.
%   The mean wind is constant (the wind-rate states are dropped), as are the gust and the GNSS
%   Gauss-Markov states (as BND_GRAMIAN), so the window information is about the constants and the
%   kinematic states at t0:
%     W = sum_k Phi_k' H_k' R^-1 H_k Phi_k,   scaled Ws = D W D, D the prior std (BND_QC).
%   G.rank, G.n: numerical rank of Ws (eigenvalues above b.null_tol times the largest) and size.
%   G.sep_kd: separability of the horizontal drag scale (k_d x, y) from all other states,
%     the smallest generalised eigenvalue of (Schur complement of the k_d block, k_d block):
%     1 = its information is not shared with any other state, 0 = it is fully confounded
%     (1 - sep_kd is the largest squared canonical correlation with the rest).
I = bnd_index();
drop = [I.e.wg, I.e.beta, I.e.wd];
keep = setdiff(1:I.ne, drop);
nr = numel(keep);
k0 = find(lin.t >= t0 - 1e-9, 1, 'first');
k1 = find(lin.t <= t1 + 1e-9, 1, 'last');
Ra = [ones(1, 3)*(b.acc_density^2/b.dt), ones(1, 3)*(b.mag_density^2/b.dt)];
Rg = [b.gnss_white^2, b.gnss_white^2, b.gnss_white_v^2];
W = zeros(nr);
Phi = eye(nr);
for k = k0:k1
    rows = [lin.rows.acc, lin.rows.mag];
    Rk = Ra;
    if mod(k - 1, b.gnss_every) == 0
        rows = [rows, lin.rows.gnss];
        Rk = [Rk, Rg];
    end
    H = lin.H(rows, keep, k)*Phi;
    W = W + H.'*diag(1./Rk)*H;
    Phi = bnd_expm(lin.A(keep, keep, k)*b.dt)*Phi;
end
[~, P0] = bnd_qc(b, bnd_opt(b));
D = diag(sqrt(diag(P0(keep, keep))));
Ws = D*W*D;
Ws = 0.5*(Ws + Ws.');
lam = eig(Ws);
G.n = nr;
G.rank = sum(lam > b.null_tol*max(lam));
ik = find(ismember(keep, I.e.kd(1:2)));
ir = setdiff(1:nr, ik);
Wkk = Ws(ik, ik);
Wkr = Ws(ik, ir);
Wrr = Ws(ir, ir);
[U, L] = eig(0.5*(Wrr + Wrr.'));
l = diag(L);
z = l > b.null_tol*max(lam);
S = Wkk - Wkr*U(:, z)*diag(1./l(z))*U(:, z).'*Wkr.';
S = 0.5*(S + S.');
if min(eig(Wkk)) <= b.null_tol*max(lam)
    G.sep_kd = 0;
else
    G.sep_kd = max(min(real(eig(S, Wkk))), 0);
end
end
