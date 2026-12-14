function out = s5_q1_gramian()
%S5_Q1_GRAMIAN Q1 of S5_design.md Sections 10-11: can e3x observe the vertical wind (state 39, vertical mean wind, and the
%   vertical gust state) well enough for E2 to identify a vertical law (sigma_v, T_v, q_wz) in flight?  No flight, no seed,
%   no random number: deterministic linear-Gaussian analysis of e3x (E3X_DYN, E3X_MEAS, E3X_STEP's Q and update).
%   Report: analysis/staged/env/S5_Q1_vertical.md.  Runs in Octave (octave-cli; addpath('checks'); add_project_paths;
%   s5_q1_gramian) in about 10-20 min; prints one block per scenario and returns the numbers in out.
%
%   CRITERIA, fixed before the first run (committed with this file; not changed after the numbers):
%   Setup. e3x as built (em = E3X_MODEL, E0-3D settings, estimator drag D2 = the truth-nominal CB value, u_drag = 0), prior P0
%   = em.P0 with the vertical mean wind given the SAME prior std as the horizontal mean wind (em.P0 inert value 0 would pin it)
%   and q_wz = q_wbar (the horizontal density); GIẢ THUYẾT that this is the fair reference. Nominal states: quasi-static trim
%   along the path (thrust from the controller's force balance, estimator's body-xy drag, tilt limit 45 deg), gyro 0,
%   biases / scales 0, kd 1, constant mean wind. Linearisation: F = E3X_DYN, H = E3X_MEAS (acc x, y + heading, every 200 Hz
%   step), baro every 10 steps, GNSS position every 40 steps (as e3x); filter covariance by the Joseph update with the
%   consider states (kd, Sa, Sg) excluded from the gain (as E3X_STEP), Q rebuilt as in E3X_STEP. Paths: straight cruise at
%   5 m/s North (F constant) and the repeated figure-eight (Gerono lemniscate, T8 = 45 s, half width 10 m and 60 m, rest to
%   rest, heading held, F re-linearised every 0.05 s). Wind (toward): headwind [-6; 0; 0] and crosswind [0; 6; 0] m/s.
%   Measurement sets: 'base' = e3x as built; 'velH' = base + GNSS velocity north, east (hypothetical, e3x does not fuse it);
%   'vel3' = base + GNSS velocity north, east, down. GNSS velocity noise: mid of n3.gnss_vel.sigma_range, vertical x
%   n3.gnss_vel.vert. Windows: the first 60 s and the first 150 s of the GNSS phase (all measurements present throughout).
%   Metrics for the wind states (mean wind N, E, D; gust N, E, D):
%     g = 1 - P_post / P_prior   (Kalman covariance, Q included, at the end of the window; P_prior = the diagonal of em.P0)
%     std_crb  Schur-complement std of the same states from the deterministic information over the window (Q = 0, flat on
%              the other 33 states except their prior), the Cramer-Rao-type bound for the initial values
%   Classification of a state, by g only: IDENTIFIABLE g >= 0.5; WEAK 0.1 <= g < 0.5; NOT IDENTIFIABLE g < 0.1 (the filter
%   learns less than a tenth of the prior variance, so the 'observed' series E2 would feed its law is the prior and the
%   model). The vertical law (sigma_v, T_v, q_wz) is called identifiable in a scenario only if BOTH vertical states (mean
%   wind D and gust D) are IDENTIFIABLE; the comparison reference is the horizontal states of the same scenario. These
%   thresholds are GIẢ THUYẾT (no source), set here to make the verdict mechanical.
root = add_project_paths();
for d = {'wpr', 'wpn', 'p3d'}
    addpath(fullfile(root, 'experiments', d{1}));
end
p = params_default();
c = sk8_px4_params(p);
pw = wpn_sk8px4(p, wpr_params(p), c, 'WORST');
p3 = p3_sk8px4(p3_params(pw), c);
mp = p3_mission_params(pw, p3);
n3 = p3n_params(pw, p3);
M = n3.mis;
wnom = M.nom_speed*[cos(M.nom_dir); sin(M.nom_dir); 0];
em = e3x_model(pw, c, p3, zeros(3, 1), zeros(2, 1), wnom, M.nom_sigma, n3.e3x);
ix = em.ix;
sig0_h = sqrt(em.P0(ix.wbar(1), ix.wbar(1)));
em = e3x_model(pw, c, p3, zeros(3, 1), zeros(2, 1), wnom, M.nom_sigma, n3.e3x, struct('sig0_wz', sig0_h, 'q_wz', em.q_wbar));
P0 = em.P0;
n = ix.n;
dt = em.dt;
sv = mean(n3.gnss_vel.sigma_range);
Rv = diag((sv*[1; 1; n3.gnss_vel.vert]).^2);
tw = [60 150];                          % window lengths [s]
nrec = round(0.05/dt);                  % re-linearisation interval of the figure-eight [steps]
T8 = pw.proto2d.traj.t_stop - pw.proto2d.traj.t_start;
trajs = {struct('name', 'cruise', 'kind', 'cruise', 'A', 0), struct('name', 'f8_10', 'kind', 'f8', 'A', 10), ...
    struct('name', 'f8_60', 'kind', 'f8', 'A', 60)};
winds = {struct('name', 'head6', 'w', [-6; 0; 0]), struct('name', 'cross6', 'w', [0; 6; 0])};
meas = {'base', 'velH', 'vel3'};
names = {'wbar N', 'wbar E', 'wbar D', 'gust N', 'gust E', 'gust D'};
G = [ix.wbar(1), ix.wbar(2), ix.wz, ix.wg(1), ix.wg(2), ix.wg(3)];
out = struct('traj', {}, 'wind', {}, 'meas', {}, 'g', {}, 'std_crb', {}, 'post_std', {}, 'prior_std', {}, 'tilt_max', {}, 'class', {});
nk = round(max(tw)/dt);
Rbar = em.R_acc(:);
for it = 1:numel(trajs)
    for iw = 1:numel(winds)
        for im = 1:numel(meas)
            tr = trajs{it};
            w3 = winds{iw}.w;
            P = P0;
            Phi0 = eye(n);
            Info = inv_psd(P0);
            g = zeros(numel(tw), numel(G));
            sc = zeros(numel(tw), numel(G));
            ps = zeros(numel(tw), numel(G));
            tilt_max = 0;
            for k = 1:nk
                if k == 1 || (~strcmp(tr.kind, 'cruise') && mod(k - 1, nrec) == 0)
                    [x, acc, tilt] = nominal(tr, (k - 1)*dt, w3, em, mp, pw, T8);
                    tilt_max = max(tilt_max, tilt);
                    [F, ~, ~] = e3x_dyn(x, zeros(3, 1), acc, em);
                    [~, H3] = e3x_meas(x, em);
                    Phi = eye(n) + F*dt;
                    Q = qmat(x, em, ix);
                end
                H = H3;
                Rm = diag([Rbar; em.R_head]);
                if mod(k, em.baro_every) == 0
                    Hb = zeros(1, n);
                    Hb(3) = -1;
                    Hb(ix.bb) = 1;
                    H = [H; Hb];
                    Rm = blkdiag(Rm, em.R_baro);
                end
                if mod(k, em.gnss_every) == 0
                    Hg = zeros(3, n);
                    Hg(:, ix.p) = eye(3);
                    Hg(:, ix.beta) = eye(3);
                    H = [H; Hg];
                    Rm = blkdiag(Rm, em.R_gnss);
                    if ~strcmp(meas{im}, 'base')
                        nv = 2 + strcmp(meas{im}, 'vel3');
                        Hv = zeros(nv, n);
                        Hv(:, ix.v(1:nv)) = eye(nv);
                        H = [H; Hv];
                        Rm = blkdiag(Rm, Rv(1:nv, 1:nv));
                    end
                end
                % filter covariance (Joseph, consider states excluded from the gain)
                P = Phi*P*Phi.' + Q;
                K = P*H.'/(H*P*H.' + Rm);
                K(ix.consider, :) = 0;
                IKH = eye(n) - K*H;
                P = IKH*P*IKH.' + K*Rm*K.';
                P = (P + P.')/2;
                % deterministic information over the window (Q = 0): Phi0 maps the state at the window start to now
                Phi0 = Phi*Phi0;
                HP = H*Phi0;
                Info = Info + HP.'*(Rm\HP);
                iw_ = find(k*dt >= tw - dt/2 & k*dt <= tw + dt/2, 1);
                if ~isempty(iw_)
                    g(iw_, :) = 1 - diag(P(G, G)).'./diag(P0(G, G)).';
                    ps(iw_, :) = sqrt(diag(P(G, G))).';
                    N = setdiff(1:n, G);
                    IG = Info(G, G) - Info(G, N)*(Info(N, N)\Info(N, G));
                    sc(iw_, :) = sqrt(diag(inv_psd(IG))).';
                end
            end
            r = struct('traj', tr.name, 'wind', winds{iw}.name, 'meas', meas{im}, 'g', g, 'std_crb', sc, 'post_std', ps, ...
                'prior_std', sqrt(diag(P0(G, G))).', 'tilt_max', tilt_max);
            r.class = cell(numel(tw), numel(G));
            for a = 1:numel(tw)
                for b = 1:numel(G)
                    r.class{a, b} = classify(g(a, b));
                end
            end
            out(end + 1) = r; %#ok<AGROW>
            fprintf('\n== %s, wind %s, %s, max tilt %.1f deg\n', tr.name, winds{iw}.name, meas{im}, tilt_max*180/pi);
            fprintf('  state       prior std | post std 60 s, 150 s | g 60 s, 150 s | CRB std 60 s, 150 s | class 60 s / 150 s\n');
            for b = 1:numel(G)
                fprintf('  %-8s   %9.4g | %9.4g %9.4g | %6.3f %6.3f | %9.4g %9.4g | %s / %s\n', names{b}, r.prior_std(b), ...
                    ps(1, b), ps(2, b), g(1, b), g(2, b), sc(1, b), sc(2, b), r.class{1, b}, r.class{2, b});
            end
            vert_ok = all(g(:, [3 6]) >= 0.5, 2).';
            fprintf('  vertical law identifiable (both D states g >= 0.5), windows 60 / 150 s: %d / %d\n', vert_ok);
        end
    end
end
end

function s = classify(g)
if g >= 0.5
    s = 'IDENT';
elseif g >= 0.1
    s = 'WEAK';
else
    s = 'NOT';
end
end

function Pinv = inv_psd(P)
% inverse of a symmetric positive (semi)definite matrix by its eigen-decomposition (floor on the smallest eigenvalues)
P = (P + P.')/2;
[V, D] = eig(P);
d = max(diag(D), max(diag(D))*1e-14);
Pinv = V*diag(1./d)*V.';
end

function Q = qmat(x, em, ix)
% process noise of E3X_STEP at the nominal state x
n = ix.n;
dt = em.dt;
R = quat2rot_hamilton(x(ix.nq));
tw = [em.tau_h; em.tau_h; em.tau_v];
ag = exp(-dt./tw);
sw = [em.sig_h; em.sig_h; em.sig_v];
ab = exp(-dt/em.beta_tau);
qd = zeros(n, 1);
qd(ix.v) = em.q_v^2*dt;
qd(ix.th) = em.gyro_nd^2*dt;
qd(ix.ba) = em.q_ba^2*dt;
qd(ix.bg) = em.q_bg^2*dt;
qd(ix.wbar) = em.q_wbar^2*dt;
qd(ix.wz) = em.q_wz^2*dt;
qd(ix.wg) = sw.^2.*(1 - ag.^2);
qd(ix.beta) = em.beta_sig.^2*(1 - ab^2);
Q = diag(qd);
Q(ix.v, ix.v) = Q(ix.v, ix.v) + em.acc_nd^2*dt*(R(:, 3)*R(:, 3).');
end

function [x, acc, tilt] = nominal(tr, t, w3, em, mp, pw, T8)
% quasi-static nominal state of e3x on the path at time t in the constant mean wind w3 (toward, NED): the controller's force
% balance with the estimator's body-xy drag, heading psi0 = 0, tilt limit mp.c.tilt_max
if strcmp(tr.kind, 'cruise')
    v = [mp.v; 0; 0];
    a = zeros(3, 1);
    pp = [mp.v*t; 0; -mp.alt];
else
    A = tr.A;
    u = mod(t, T8)/T8;
    phi = 2*pi*u - sin(2*pi*u);
    dphi = 2*pi*(1 - cos(2*pi*u))/T8;
    ddphi = (2*pi)^2*sin(2*pi*u)/T8^2;
    pp = [A*-sin(phi); A*sin(2*phi)/2; -mp.alt];
    v = [A*[-cos(phi); cos(2*phi)]*dphi; 0];
    a = [A*([sin(phi); -2*sin(2*phi)]*dphi^2 + [-cos(phi); cos(2*phi)]*ddphi); 0];
end
g = em.g;
m = em.m;
R = eye(3);
for it = 1:20
    vb = R.'*(v - w3);
    fd = -(em.dm.d0 + sqrt(vb.'*vb)*(em.dm.D2*vb));
    d = R*[fd(1:2)/m; 0];
    Fv = m*(a - [0; 0; g] - d);
    Fv(3) = min(Fv(3), -0.1*m*g);
    h = norm(Fv(1:2));
    tmax = tan(mp.c.tilt_max)*(-Fv(3));
    if h > tmax
        Fv(1:2) = Fv(1:2)*tmax/h;
    end
    T = norm(Fv);
    zb = -Fv/T;
    ph = asin(min(max(-zb(2), -1), 1));
    th = atan2(zb(1), zb(3));
    cf = cos(ph); sf = sin(ph); ct = cos(th); st = sin(th);
    R = [ct, sf*st, cf*st; 0, cf, -sf; -st, sf*ct, cf*ct];       % heading psi0 = 0 (cos 0, sin 0 folded)
end
tilt = acos(min(R(3, 3), 1));
ix = em.ix;
x = zeros(ix.nwz, 1);
x(ix.np) = pp;
x(ix.nv) = v;
x(ix.nq) = rot2quat(R);
r = zeros(numel(ix.nrest), 1);
r(7:8) = w3(1:2);
r(19:21) = 1;
x(ix.nrest) = r;
acc = [0; 0; -T/m];
end

function q = rot2quat(R)
t = trace(R);
if t > 0
    s = 2*sqrt(1 + t);
    q = [s/4; (R(3, 2) - R(2, 3))/s; (R(1, 3) - R(3, 1))/s; (R(2, 1) - R(1, 2))/s];
else
    [~, i] = max(diag(R));
    switch i
        case 1
            s = 2*sqrt(1 + R(1, 1) - R(2, 2) - R(3, 3));
            q = [(R(3, 2) - R(2, 3))/s; s/4; (R(1, 2) + R(2, 1))/s; (R(1, 3) + R(3, 1))/s];
        case 2
            s = 2*sqrt(1 + R(2, 2) - R(1, 1) - R(3, 3));
            q = [(R(1, 3) - R(3, 1))/s; (R(1, 2) + R(2, 1))/s; s/4; (R(2, 3) + R(3, 2))/s];
        otherwise
            s = 2*sqrt(1 + R(3, 3) - R(1, 1) - R(2, 2));
            q = [(R(2, 1) - R(1, 2))/s; (R(1, 3) + R(3, 1))/s; (R(2, 3) + R(3, 2))/s; s/4];
    end
end
q = q/norm(q);
end
