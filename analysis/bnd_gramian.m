function G = bnd_gramian(lin, nom, b, opt)
%BND_GRAMIAN Deterministic observability Gramian of the outage window, null space and tilt bound.
%   G = BND_GRAMIAN(lin, nom, b, opt) over [t_loss, t_loss + b.T_metric] along
%   the nominal trajectory, with the sensors of the outage under opt (BND_PCRB):
%   accelerometer and magnetometer, the barometer if opt.baro, the uplink if
%   opt.uplink. No process noise and no prior: the wind is a pure ramp
%   (A(wd, wd) = 0) and the gust and GNSS error states are dropped (27 states).
%   W = sum_k Phi_k' H_k' R^-1 H_k Phi_k (Phi from BND_EXPM) is the Fisher information of the
%   window in the error state at t_loss (white sensor noise only).
%
%   Rank and null space: on the scaled Gramian D W D, D the prior std of
%   BND_QC; eigenvalues below b.null_tol times the largest are null. G.full
%   (all 27 states unknown), and two conditional readings that say what hides
%   the tilt: G.cal_known (b_a, b_g, k_d, b_m known: only the wind ramp can
%   hide it) and G.wd_known (wind rate known: only the calibration can hide
%   it). Each (NULL_SPLIT) splits the null space into
%     pos  position p_N, p_E, p_D
%     off  ground velocity and mean wind shifted together (N, E, D)
%     yaw  the whole scene turned about the vertical (p, v, wm turned, yaw),
%          with the magnetometer error b_m = R'(e_z x B) that hides it from
%          the magnetometer
%   (candidates at t_loss, counted only if they lie in the null space), tilt-free
%   rest directions (n_cal: b_a, k_d, b_m, airspeed, wind rate without tilt) and
%   n_tilt tilt-carrying ones (SVD of the tilt rows of the rest, scaled
%   coordinates). A tilt-carrying direction is written per 1 mrad of tilt in
%   physical units (components above b.line_tol of the largest in prior std),
%   with its rotation axis (tilt_N, tilt_E, yaw_D normalised) and the angles of
%   that axis to the air-relative velocity and to the magnetic field.
%
%   Exact tilt bound (G.tilt_sig, descending): the structural part is removed;
%   eigenvalues below b.exact_null_tol times the largest are exact zeros, and a
%   tilt with a share above b.leak_tol along them is not separable (Inf; if only
%   one tilt combination leaks, the orthogonal one, G.fixed_axis, keeps its
%   bound). Otherwise the 2 x 2 tilt covariance is C W^+ C'.
%   Excitation index: the same Gramian with the prior std D as a unit prior
%   (no process noise, no GNSS phase) gives a finite tilt bound G.tilt_sig_reg;
%   G.index = log10(sig0_tilt^2/sigma_reg,max^2), the decades of tilt variance
%   the window removes from the levelling prior b.sig0.tilt.
I = bnd_index();
drop = [I.e.wg, I.e.beta];
keep = setdiff(1:I.ne, drop);
nr = numel(keep);
names = I.names(keep);
k0 = find(lin.t >= b.t_loss - 1e-9, 1, 'first');
k1 = k0 + round(b.T_metric/b.dt);
rows = [lin.rows.acc, lin.rows.mag];
Rinv = [ones(1, 3)/(b.acc_density^2/b.dt), ones(1, 3)/(b.mag_density^2/b.dt)];
if opt.baro
    rows = [rows, lin.rows.baro];
    Rinv = [Rinv, 1/(b.baro_density^2/b.dt)];
end
up_rows = [];
if ~isempty(opt.uplink)
    up_rows = lin.rows.uplink;
    Rup = ones(1, 2)/(opt.uplink^2 + b.uplink_extra^2);
end
wd = find(ismember(keep, I.e.wd));
W = zeros(nr);
Phi = eye(nr);
for k = k0:k1
    H = lin.H(rows, keep, k)*Phi;
    W = W + H.'*diag(Rinv)*H;
    if ~isempty(up_rows) && mod(k - k0, b.uplink_every) == 0
        Hu = lin.H(up_rows, keep, k)*Phi;
        W = W + Hu.'*diag(Rup)*Hu;
    end
    A = lin.A(keep, keep, k);
    A(wd, wd) = 0;
    Phi = bnd_expm(A*b.dt)*Phi;
end
W = 0.5*(W + W.');
[~, P0] = bnd_qc(b, opt);
D = diag(sqrt(diag(P0(keep, keep))));
Ws = D*W*D;
Ws = 0.5*(Ws + Ws.');
G.W = W;
G.D = D;
G.keep = keep;
G.names = names;
G.n = nr;

% structural candidates (raw coordinates at t_loss) and axes
x0 = nom.x(:, k0);
R = quat2rot_hamilton(x0(I.x.q));
ez = [0; 0; 1];
e = @(nm) double(strcmp(names, nm)).';
c.pos = [e('p_N'), e('p_E'), e('p_D')];
c.off = [e('v_N') + e('wm_N'), e('v_E') + e('wm_E'), e('v_D') + e('wm_D')];
y = zeros(I.ne, 1);
y(I.e.p) = cross(ez, x0(I.x.p));
y(I.e.v) = cross(ez, x0(I.x.v));
y(I.e.th) = ez;
y(I.e.wm) = cross(ez, x0(I.x.wm));
y(I.e.bm) = R.'*cross(ez, b.B(:));
c.yaw = y(keep);
c.air = x0(I.x.v) - x0(I.x.wm);
c.B = b.B(:);

all_states = 1:nr;
cal = find(ismember(keep, [I.e.ba, I.e.bg, I.e.kd, I.e.bm]));
G.full = null_split(Ws, D, all_states, c, names, b);
G.cal_known = null_split(Ws, D, setdiff(all_states, cal), c, names, b);
G.wd_known = null_split(Ws, D, setdiff(all_states, wd), c, names, b);
G.rank = G.full.rank;
G.lam = G.full.lam;
G.gap = G.full.gap;

% exact tilt bound on the non-structural part
Q = G.full.Q;
C = [e('tilt_N'), e('tilt_E')].'*D;
if isempty(Q)
    Pc = eye(nr);
else
    Pc = null(Q.');
end
Wp = Pc.'*Ws*Pc;
[Uc, Lc] = eig(0.5*(Wp + Wp.'));
lc = diag(Lc);
z = lc < b.exact_null_tol*max(lc);
CP = C*Pc*Uc;
Ct = CP(:, ~z)*diag(1./lc(~z))*CP(:, ~z).';
G.tilt_cov = 0.5*(Ct + Ct.');
G.tilt_sig = sort(sqrt(max(eig(G.tilt_cov), 0)), 'descend');
G.fixed_axis = [];
Cz = CP(:, z);
sz = [svd(Cz); 0; 0];
G.leak = sz(1)/norm(CP, 'fro');
nleak = sum(sz > b.leak_tol*norm(CP, 'fro'));
if nleak == 1
    % one tilt combination leaks into the exact zeros; the orthogonal one is fixed
    [Uz, ~, ~] = svd(Cz);
    G.fixed_axis = Uz(:, 2);
    G.tilt_sig = [Inf; sqrt(G.fixed_axis.'*G.tilt_cov*G.fixed_axis)];
elseif nleak >= 2
    G.tilt_sig = [Inf; Inf];
end

% regularised bound (unit prior in scaled coordinates): the excitation index
Creg = C*((Ws + eye(nr))\C.');
G.tilt_sig_reg = sort(sqrt(max(eig(0.5*(Creg + Creg.')), 0)), 'descend');
G.index = log10(b.sig0.tilt^2/G.tilt_sig_reg(1)^2);
end

function s = null_split(Ws, D, sel, c, names, b)
% Null space of the scaled Gramian restricted to the states sel (the others known).
n = numel(names);
Wk = Ws(sel, sel);
[V, L] = eig(0.5*(Wk + Wk.'));
[lam, o] = sort(diag(L), 'descend');
V = V(:, o);
lam = max(lam, 0);
nul = lam < b.null_tol*lam(1);
s.n = numel(sel);
s.rank = sum(~nul);
s.null_dim = sum(nul);
s.lam = lam/lam(1);
s.gap = [max([lam(nul); 0]), min(lam(~nul))]/lam(1);
Ns = zeros(n, sum(nul));
Ns(sel, :) = V(:, nul);
Di = diag(1./diag(D));
[s.n_pos, Q1] = part_in(Ns, Di*c.pos);
[s.n_off, Q2] = part_in(Ns, Di*c.off);
[s.n_yaw, Q3] = part_in(Ns, Di*c.yaw);
Q = orth([Q1, Q2, Q3]);
s.Q = Q;
Er = Ns;
if ~isempty(Q)
    Er = Ns - Q*(Q.'*Ns);
end
[U, Sg, ~] = svd(Er, 'econ');
kr = sum(diag(Sg) > 1e-6);
Nr = U(:, 1:kr);
it = [find(strcmp(names, 'tilt_N')), find(strcmp(names, 'tilt_E'))];
iy = find(strcmp(names, 'yaw_D'));
Cr = D(it, it)*Nr(it, :);
nt = 0;
Vt = eye(kr);
if kr > 0
    [~, St, Vt] = svd(Cr);
    st = diag(St(1:min(2, kr), 1:min(2, kr)));
    nt = sum(st > 1e-6);
end
s.n_tilt = nt;
s.n_cal = kr - nt;
s.tilt_dirs = D*Nr*Vt(:, 1:nt);
calv = D*Nr*Vt(:, nt + 1:kr);
s.cal_states = {};
if ~isempty(calv)
    sc = sqrt(sum((Di*calv).^2, 2));
    s.cal_states = names(sc > b.line_tol*max(sc));
end
s.lines = cell(1, nt);
s.axis = zeros(3, nt);
s.ang_air = zeros(1, nt);
s.ang_B = zeros(1, nt);
for j = 1:nt
    v = s.tilt_dirs(:, j);
    v = 1e-3*v/norm(v(it));
    if v(it(1)) < 0
        v = -v;
    end
    a = v([it, iy]);
    a = a/norm(a);
    s.axis(:, j) = a;
    s.ang_air(j) = acos(min(abs(a.'*c.air)/norm(c.air), 1));
    s.ang_B(j) = acos(min(abs(a.'*c.B)/norm(c.B), 1));
    vs = abs(Di*v);
    [~, ord] = sort(vs, 'descend');
    parts = {};
    for i = ord(:).'
        if vs(i) > b.line_tol*max(vs)
            parts{end+1} = sprintf('%+.3g %s', v(i), names{i}); %#ok<AGROW>
        end
    end
    s.lines{j} = strjoin(parts, ' ');
end
end

function [m, P] = part_in(N, A)
% Dimension and basis of the part of span(N) that lies in span(A) (as TWS_NULL_SUMMARY).
if isempty(N)
    m = 0;
    P = zeros(size(A, 1), 0);
    return;
end
A = orth(A);
[U, ~, ~] = svd(N.'*A);
c = svd(N.'*A);
inside = c > 1 - 1e-8;
P = N*U(:, find(inside));
m = size(P, 2);
end
