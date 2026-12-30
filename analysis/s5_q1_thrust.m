function out = s5_q1_thrust(mode)
%S5_Q1_THRUST Does a thrust model (thrust from the motor commands) reduce the HORIZONTAL position / wind error of e3x after
%   GNSS loss, and not only make the vertical wind identifiable?  User question 2026-12-13.  No flight, no seed, no random
%   number: deterministic linear-Gaussian analysis, the machinery and the cases of s5_q1_gramian.m (linearised e3x, Joseph
%   update with the consider states kd, Sa, Sg out of the gain, Q as E3X_STEP).  Report: analysis/staged/env/S5_Q1_thrust.md.
%   Octave: octave-cli; addpath('checks'); add_project_paths; s5_q1_thrust   (about 15-30 min; prints one block per case).
%   s5_q1_thrust('smoke') = 2 s of simulated time per case and the finite-difference check of the new Jacobians, prints no
%   result numbers (code check only).
%
%   CRITERIA, fixed before the first run (committed with this file; never changed after the numbers):
%   VERDICT (horizontal benefit) = the MEDIAN over the 12 cases (3 paths x 2 winds x 2 loss times) of
%       ratio60 = sigma_h(with thrust, 60 s after the loss) / sigma_h(without thrust, 60 s after the loss),
%   sigma_h = sqrt(P_NN + P_EE) of the posterior covariance propagated open loop (no GNSS; accelerometer x/y, heading and
%   barometer stay) from the covariance at the loss.  BASE configuration only (below); the sensitivity configurations are
%   reported, not used for the verdict.
%       CLEAR   if the median ratio60 <= 0.8
%       SMALL   if 0.8 < median ratio60 <= 0.95
%       NONE    if the median ratio60 > 0.95
%   Secondary numbers (printed, no threshold): ratios at 30 s and 120 s; g = 1 - P_post/P_prior at the loss time for the
%   vertical wind states (mean D, gust D), the horizontal wind (mean N, E; gust N, E) and the tilt states (th1, th2, th3), with and
%   without thrust.  g classes of S5_Q1 (IDENT >= 0.5, WEAK 0.1-0.5, NOT < 0.1) are GIẢ THUYẾT, as there.
%
%   Cases (as s5_q1_gramian): straight cruise 5 m/s North; repeated figure-eight (T8 = 45 s, half width 10 m and 60 m, heading
%   held); headwind [-6; 0; 0] and crosswind [0; 6; 0] m/s (toward); GNSS phase windows 60 s and 150 s = the loss times.  Prior
%   P0 = em.P0 with the vertical mean wind prior = the horizontal one and q_wz = q_wbar (as s5_q1_gramian).  Nominal states =
%   the same quasi-static trim (xy drag, tilt limit 45 deg); the nominal thrust of the thrust arm is T + drag_z so that its
%   nominal specific force equals the one of the arm without thrust.
%   ARM A ('without'): e3x as built: accelerometer z is an INPUT of the velocity dynamics (noise acc_nd), drag along body z is not modelled.
%   ARM B ('with'): the accelerometer-z input is REPLACED by the thrust model: the specific force along body z is predicted as
%       f_z = (-T_model + fd_z)/m - nu,   T_model = kT_hat*S,   S = sum of the squared rotor speeds from the motor commands
%       (known input), fd_z = the body-z drag of the e3x drag law (all three axes now enter the velocity dynamics), and
%       accelerometer z becomes a MEASUREMENT  a_z = f_z + b_a,z + noise  (variance em.R_acc, as x and y).  Two new states:
%       eps = relative error of kT (STATE, broad prior, random walk) and nu = thrust error not predicted by the commands
%       (fast Ornstein-Uhlenbeck, in specific-force units), entering BOTH the velocity dynamics and the z measurement.
%   Parameters of arm B (tags as in CLAUDE.md):
%       prior std of eps          0.10   STATE: broad prior = top of p3.sk8.thrust_err_range [0 0.05 0.10] (user; GIẢ THUYẾT: read as 1 sigma)
%       std of nu / (T_model/m)   0.02   RANGE [0.005 0.02 0.05]: motor-command-to-thrust error that the commands do not
%                                        predict (battery sag, propeller inflow, ESC quantisation); the top 0.05 = the middle of
%                                        p3.sk8.thrust_err_range; the lower end is the optimistic one.  Base = geometric middle (GIẢ THUYẾT).
%       correlation time of nu    p3.plat(1).tau_up = 0.05 s   SOURCE: middle of p3.sk8.tau_up_range (user, not published)
%       random walk of eps        0.05 per sqrt(150 s)  RANGE [0 0.05]: kT drifts with advance ratio and supply voltage (GIẢ THUYẾT, no source); sensitivity 0
%       eps prior sensitivities   [0.05 0.30]
%   The IMU z-axis scale / cross-axis is not modelled (as in the xy rows only Sa exists); the accelerometer z noise = em.R_acc.
root = add_project_paths();
for d = {'wpr', 'wpn', 'p3d'}
    addpath(fullfile(root, 'experiments', d{1}));
end
smoke = nargin > 0 && strcmp(mode, 'smoke');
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
S.em = em; S.ix = ix; S.mp = mp; S.pw = pw; S.dt = em.dt; S.n = ix.n;
S.T8 = pw.proto2d.traj.t_stop - pw.proto2d.traj.t_start;
S.nrec = round(0.05/em.dt);
S.tw = [60 150];                         % loss times [s]
S.tl = [30 60 120];                      % open-loop horizons [s]
S.G = [ix.wbar(1), ix.wbar(2), ix.wz, ix.wg(1), ix.wg(2), ix.wg(3), ix.th(1), ix.th(2), ix.th(3)];
S.gnames = {'wbar N', 'wbar E', 'wbar D', 'gust N', 'gust E', 'gust D', 'tilt 1', 'tilt 2', 'tilt 3'};
base.eps_std = p3.sk8.thrust_err_range(3);          % [-] STATE prior, see header
base.nu_rel = 0.02;                                 % [-] RANGE, see header
base.nu_tau = p3.plat(1).tau_up;                    % [s] SOURCE: p3.sk8.tau_up_range(2)
base.q_eps = 0.05/sqrt(150);                        % [1/sqrt(s)] RANGE, see header
trajs = {struct('name', 'cruise', 'kind', 'cruise', 'A', 0), struct('name', 'f8_10', 'kind', 'f8', 'A', 10), ...
    struct('name', 'f8_60', 'kind', 'f8', 'A', 60)};
winds = {struct('name', 'head6', 'w', [-6; 0; 0]), struct('name', 'cross6', 'w', [0; 6; 0])};
if smoke
    S.tw = [1 2];
    S.tl = [0.5 1 1.5];
    fd_check(S, base, trajs{3}, winds{1}.w);
end
sens = {struct('name', 'nu_rel 0.005', 'f', 'nu_rel', 'v', 0.005), struct('name', 'nu_rel 0.05', 'f', 'nu_rel', 'v', 0.05), ...
    struct('name', 'eps_std 0.05', 'f', 'eps_std', 'v', 0.05), struct('name', 'eps_std 0.30', 'f', 'eps_std', 'v', 0.30), ...
    struct('name', 'q_eps 0', 'f', 'q_eps', 'v', 0)};
if smoke
    sens = {};
end
out = struct('traj', {}, 'wind', {}, 'tloss', {}, 'g_A', {}, 'g_B', {}, 'sig_A', {}, 'sig_B', {}, 'ratio', {}, 'sens', {});
for it = 1:numel(trajs)
    for iw = 1:numel(winds)
        tr = trajs{it};
        w3 = winds{iw}.w;
        rA = run_case(tr, w3, 'A', base, S);
        rB = run_case(tr, w3, 'B', base, S);
        for il = 1:numel(S.tw)
            o.traj = tr.name; o.wind = winds{iw}.name; o.tloss = S.tw(il);
            o.g_A = rA.g(il, :); o.g_B = rB.g(il, :);
            o.sig_A = rA.sig(il, :); o.sig_B = rB.sig(il, :);
            o.ratio = rB.sig(il, :)./rA.sig(il, :);
            o.sens = [];
            out(end + 1) = o; %#ok<AGROW>
            if ~smoke
                fprintf('\n== %s, wind %s, loss at %d s, max tilt %.1f deg\n', o.traj, o.wind, o.tloss, rA.tilt_max*180/pi);
                fprintf('  g at the loss (A = without thrust, B = with):\n');
                for b = 1:numel(S.G)
                    fprintf('    %-8s  A %6.3f  B %6.3f\n', S.gnames{b}, o.g_A(b), o.g_B(b));
                end
                fprintf('  horizontal position sigma [m] after the loss, open loop, at 0 / %d / %d / %d s:\n', S.tl);
                fprintf('    A  %8.3f %8.3f %8.3f %8.3f\n', o.sig_A);
                fprintf('    B  %8.3f %8.3f %8.3f %8.3f\n', o.sig_B);
                fprintf('    ratio B/A  %6.3f %6.3f %6.3f %6.3f\n', o.ratio);
            end
        end
        for is = 1:numel(sens)
            cf = base;
            cf.(sens{is}.f) = sens{is}.v;
            rS = run_case(tr, w3, 'B', cf, S);
            for il = 1:numel(S.tw)
                k = (it - 1)*4 + (iw - 1)*2 + il;
                out(k).sens(is).name = sens{is}.name;
                out(k).sens(is).ratio = rS.sig(il, :)./rA.sig(il, :);
                out(k).sens(is).g_B = rS.g(il, :);
            end
        end
    end
end
if smoke
    ok = true;
    for k = 1:numel(out)
        ok = ok && all(isfinite(out(k).sig_A)) && all(isfinite(out(k).sig_B));
    end
    fprintf('smoke: %d case rows, all sigma finite: %d\n', numel(out), ok);
    return;
end
ratio = reshape([out.ratio], 4, []).';
fprintf('\n===== SUMMARY (base configuration), ratio sigma_h(with)/sigma_h(without), 12 cases =====\n');
fprintf('  case                     30 s   60 s  120 s\n');
for k = 1:numel(out)
    fprintf('  %-8s %-7s %3d s   %6.3f %6.3f %6.3f\n', out(k).traj, out(k).wind, out(k).tloss, ratio(k, 2:4));
end
med = median(ratio(:, 2:4), 1);
fprintf('  MEDIAN over cases        %6.3f %6.3f %6.3f   (min %.3f %.3f %.3f, max %.3f %.3f %.3f)\n', med, min(ratio(:, 2:4), [], 1), max(ratio(:, 2:4), [], 1));
fprintf('VERDICT (median ratio60 = %.4f): %s\n', med(2), verdict(med(2)));
gA = reshape([out.g_A], numel(S.G), []).';
gB = reshape([out.g_B], numel(S.G), []).';
fprintf('\nMedian g at the loss over the 12 cases (A without / B with thrust); min-max over cases of B in brackets:\n');
for b = 1:numel(S.G)
    fprintf('  %-8s  A %6.3f   B %6.3f  [%6.3f %6.3f]\n', S.gnames{b}, median(gA(:, b)), median(gB(:, b)), min(gB(:, b)), max(gB(:, b)));
end
fprintf('\nVertical wind g at the loss, B, per case (wbar D, gust D):\n');
for k = 1:numel(out)
    fprintf('  %-8s %-7s %3d s   A %6.3f %6.3f   B %6.3f %6.3f\n', out(k).traj, out(k).wind, out(k).tloss, gA(k, 3), gA(k, 6), gB(k, 3), gB(k, 6));
end
if ~isempty(sens)
    fprintf('\nSENSITIVITY (not used for the verdict): median ratio over the 12 cases at 30 / 60 / 120 s, and median g of wbar D, gust D, tilt 1, tilt 2\n');
    for is = 1:numel(sens)
        rr = zeros(numel(out), 4);
        gg = zeros(numel(out), numel(S.G));
        for k = 1:numel(out)
            rr(k, :) = out(k).sens(is).ratio;
            gg(k, :) = out(k).sens(is).g_B;
        end
        mg = median(gg, 1);
        fprintf('  %-14s  %6.3f %6.3f %6.3f   g %6.3f %6.3f %6.3f %6.3f   %s\n', sens{is}.name, median(rr(:, 2:4), 1), mg([3 6 7 8]), verdict(median(rr(:, 3))));
    end
end
end

function s = verdict(r)
if r <= 0.8
    s = 'CLEAR';
elseif r <= 0.95
    s = 'SMALL';
else
    s = 'NONE';
end
end

function r = run_case(tr, w3, arm, cfg, S)
% GNSS phase to max(S.tw), snapshots at the loss times, then 120 s open loop from each snapshot
ix = S.ix;
em = S.em;
dt = S.dt;
nB = S.n + 2*strcmp(arm, 'B');
P0 = zeros(nB);
P0(1:S.n, 1:S.n) = em.P0;
if strcmp(arm, 'B')
    aT0 = thrust_accel(tr, 0, w3, S);
    P0(S.n + 1, S.n + 1) = cfg.eps_std^2;
    P0(S.n + 2, S.n + 2) = (cfg.nu_rel*aT0)^2;
end
snap = round(S.tw/dt);
nk = max(snap);
Ps = advance(P0, 0, nk, true, snap, tr, w3, arm, cfg, S);
r.g = zeros(numel(S.tw), numel(S.G));
r.sig = zeros(numel(S.tw), 1 + numel(S.tl));
r.tilt_max = 0;
for il = 1:numel(S.tw)
    P = Ps{il};
    r.g(il, :) = 1 - diag(P(S.G, S.G)).'./diag(em.P0(S.G, S.G)).';
    r.sig(il, 1) = sqrt(P(ix.p(1), ix.p(1)) + P(ix.p(2), ix.p(2)));
    sn = round(S.tl/dt);
    Po = advance(P, S.tw(il), max(sn), false, sn, tr, w3, arm, cfg, S);
    for j = 1:numel(sn)
        r.sig(il, 1 + j) = sqrt(Po{j}(ix.p(1), ix.p(1)) + Po{j}(ix.p(2), ix.p(2)));
    end
end
[~, ~, r.tilt_max] = nominal(tr, 0, w3, em, S.mp, S.pw, S.T8);
if ~strcmp(tr.kind, 'cruise')
    for t = 0:0.5:S.T8
        [~, ~, tl_] = nominal(tr, t, w3, em, S.mp, S.pw, S.T8);
        r.tilt_max = max(r.tilt_max, tl_);
    end
end
end

function aT = thrust_accel(tr, t, w3, S)
% nominal model thrust per mass of arm B: T_model/m = -acc_z + fd_z/m
[x, acc] = nominal(tr, t, w3, S.em, S.mp, S.pw, S.T8);
ix = S.ix;
R = quat2rot_hamilton(x(ix.nq));
r = x(ix.nrest);
fd = e3x_drag(x(ix.nv), R, [r(7:8); x(ix.nwz)] + r(9:11), S.em.dm, r(19:21), S.em.jac_floor);
aT = -acc(3) + fd(3)/S.em.m;
end

function Ps = advance(P, t0, nsteps, gnss_on, snap, tr, w3, arm, cfg, S)
ix = S.ix;
em = S.em;
dt = S.dt;
n = size(P, 1);
Ps = cell(1, numel(snap));
for k = 1:nsteps
    if k == 1 || (~strcmp(tr.kind, 'cruise') && mod(k - 1, S.nrec) == 0)
        [Phi, Q, H0, R0] = linearize(tr, t0 + (k - 1)*dt, w3, arm, cfg, S);
    end
    H = H0;
    Rm = R0;
    if mod(k, em.baro_every) == 0
        Hb = zeros(1, n);
        Hb(3) = -1;
        Hb(ix.bb) = 1;
        H = [H; Hb]; %#ok<AGROW>
        Rm = blkdiag(Rm, em.R_baro);
    end
    if gnss_on && mod(k, em.gnss_every) == 0
        Hg = zeros(3, n);
        Hg(:, ix.p) = eye(3);
        Hg(:, ix.beta) = eye(3);
        H = [H; Hg]; %#ok<AGROW>
        Rm = blkdiag(Rm, em.R_gnss);
    end
    P = Phi*P*Phi.' + Q;
    K = P*H.'/(H*P*H.' + Rm);
    K(ix.consider, :) = 0;
    IKH = eye(n) - K*H;
    P = IKH*P*IKH.' + K*Rm*K.';
    P = (P + P.')/2;
    j = find(snap == k, 1);
    if ~isempty(j)
        Ps{j} = P;
    end
end
end

function [Phi, Q, H, Rm] = linearize(tr, t, w3, arm, cfg, S)
em = S.em;
ix = S.ix;
dt = S.dt;
n = S.n;
[x, acc] = nominal(tr, t, w3, em, S.mp, S.pw, S.T8);
[F, ~, ~] = e3x_dyn(x, zeros(3, 1), acc, em);
[~, H3] = e3x_meas(x, em);
Q39 = qmat(x, em, ix, strcmp(arm, 'A'));
Rbar = em.R_acc(:);
if strcmp(arm, 'A')
    Phi = eye(n) + F*dt;
    Q = Q39;
    H = H3;
    Rm = diag([Rbar; em.R_head]);
    return;
end
[F, Hz, aT] = lin_B(x, acc, em, ix, cfg);
nB = n + 2;
Phi = eye(nB) + F*dt;
anu = exp(-dt/cfg.nu_tau);
Q = zeros(nB);
Q(1:n, 1:n) = Q39;
Q(n + 1, n + 1) = cfg.q_eps^2*dt;
Q(n + 2, n + 2) = (cfg.nu_rel*aT)^2*(1 - anu^2);
H3p = [H3, zeros(3, 2)];
H = [H3p(1:2, :); Hz; H3p(3, :)];
Rm = diag([Rbar; Rbar(1); em.R_head]);
end

function [F, Hz, aT] = lin_B(x, acc, em, ix, cfg)
% Error-state Jacobian (41 x 41) and accelerometer-z row (1 x 41) of arm B at the nominal x.  Rows of v: a = g + R fb,
% fb = [fd_xy/m; (-T_model + fd_z)/m - nu], T_model = kT_hat S (nominal: so that fb_z = acc(3)).
n = ix.n;
m = em.m;
[F39, ~, ~] = e3x_dyn(x, zeros(3, 1), acc, em);
r = x(ix.nrest);
R = quat2rot_hamilton(x(ix.nq));
[fd, Ab, Fkd, vr] = e3x_drag(x(ix.nv), R, [r(7:8); x(ix.nwz)] + r(9:11), em.dm, r(19:21), em.jac_floor);
fb = [fd(1:2)/m; acc(3)];
aT = -acc(3) + fd(3)/m;
G = R*Ab*R.'/m;
F = zeros(n + 2);
F(1:n, 1:n) = F39;
F(ix.v, ix.v) = G;
F(ix.v, ix.th) = -skew(R*fb) + G*skew(vr);
F(ix.v, ix.wbar) = -G(:, 1:2);
F(ix.v, ix.wz) = -G(:, 3);
F(ix.v, ix.wg) = -G;
F(ix.v, ix.kd) = R*Fkd/m;
F(ix.v, ix.ba(3)) = 0;
F(ix.v, n + 1) = -aT*R(:, 3);
F(ix.v, n + 2) = -R(:, 3);
F(n + 2, n + 2) = -1/cfg.nu_tau;
Gz = Ab(3, :)*R.'/m;
Hz = zeros(1, n + 2);
Hz(ix.v) = Gz;
Hz(ix.th) = Gz*skew(vr);
Hz(ix.wbar) = -Gz(1:2);
Hz(ix.wz) = -Gz(3);
Hz(ix.wg) = -Gz;
Hz(ix.kd) = Fkd(3, :)/m;
Hz(ix.ba(3)) = 1;
Hz(n + 1) = -aT;
Hz(n + 2) = -1;
end

function fd_check(S, cfg, tr, w3)
% finite-difference check of F (velocity rows) and Hz of arm B on a nominal state with non-zero perturbations of the states
em = S.em; ix = S.ix; n = ix.n; m = em.m;
[x, acc] = nominal(tr, 7, w3, em, S.mp, S.pw, S.T8);
[F, Hz, aT] = lin_B(x, acc, em, ix, cfg);
R0 = quat2rot_hamilton(x(ix.nq));
r0 = x(ix.nrest);
f = @(d) fcn(d, x, R0, r0, em, ix, aT, acc);
h = 1e-6;
Jf = zeros(3, n + 2);
Jh = zeros(1, n + 2);
for j = 1:(n + 2)
    d = zeros(n + 2, 1);
    d(j) = h;
    [a1, z1] = f(d);
    [a2, z2] = f(-d);
    Jf(:, j) = (a1 - a2)/(2*h);
    Jh(j) = (z1 - z2)/(2*h);
end
cols = [ix.v, ix.th, ix.ba(3), ix.wbar, ix.wz, ix.wg, ix.kd, n + 1, n + 2];
ef = max(max(abs(Jf(:, cols) - F(ix.v, cols))));
eh = max(abs(Jh(cols) - Hz(cols)));
fprintf('fd_check: max |F_v - FD| = %.3g (max |F_v| = %.3g), max |Hz - FD| = %.3g (max |Hz| = %.3g)\n', ef, max(max(abs(F(ix.v, cols)))), eh, max(abs(Hz(cols))));
end

function [a, z] = fcn(d, x, R0, r0, em, ix, aT, acc)
% nonlinear acceleration (NED) and accelerometer z of arm B at the nominal perturbed by the error state d
m = em.m;
n = ix.n;
v = x(ix.nv) + d(ix.v);
th = d(ix.th);
R = (eye(3) + [0 -th(3) th(2); th(3) 0 -th(1); -th(2) th(1) 0])*R0;
ba = d(ix.ba(3));
wb = r0(7:8) + d(ix.wbar);
wz = x(ix.nwz) + d(ix.wz);
wg = r0(9:11) + d(ix.wg);
kd = r0(19:21) + d(ix.kd);
[fd, ~, ~, ~] = e3x_drag(v, R, [wb; wz] + wg, em.dm, kd, em.jac_floor);
Tm = aT*m*(1 + d(n + 1));   % nominal: (-aT*m + fd0_z)/m = acc(3) by the definition of aT
fz = (-Tm + fd(3))/m - d(n + 2);
fb = [fd(1:2)/m; fz];
a = R*fb;
z = fz + ba;
end

function S = skew(a)
S = [0, -a(3), a(2); a(3), 0, -a(1); -a(2), a(1), 0];
end

function Q = qmat(x, em, ix, with_acc_nd)
% process noise of E3X_STEP at the nominal state x (with_acc_nd false: the accelerometer z is not an input of the dynamics)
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
if with_acc_nd
    Q(ix.v, ix.v) = Q(ix.v, ix.v) + em.acc_nd^2*dt*(R(:, 3)*R(:, 3).');
end
end

function [x, acc, tilt] = nominal(tr, t, w3, em, mp, pw, T8)
% quasi-static nominal state of e3x on the path at time t in the constant mean wind w3 (toward, NED): the controller's force
% balance with the estimator's body-xy drag, heading psi0 = 0, tilt limit mp.c.tilt_max (copy of s5_q1_gramian NOMINAL)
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
