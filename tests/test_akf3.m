% TEST_AKF3 Stage S5, ticket T-A: the published noise-adaptive competitors IAE-R (Mohamed & Schwarz 1999) and VB-AKF
%   (Sarkka & Nummenmaa 2009) on the e3x core (AKF3_STEP, AKF3_INIT, AKF3_GROUP_UPDATE, AKF3_SETTINGS; S5_design.md Section 7 A).
%   S  settings: epochs reading (N = iae_N for every group) and seconds reading ('t': the same memory in seconds, per group's rate)
%   K  adaptation not yet active: AKF3_STEP equals E3X_STEP (am only <= 1e-10 with the real consider mask; with baro / GNSS the
%      mask makes sequential differ from batch: measured and printed, not asserted)
%   Q  the kernels (window means, circular buffer, VB fixed point, Joseph update) against an independent re-implementation
%      on a planted residual series; both recover the planted per-row variance within 20 %
%   B  non-adaptive sequential = batch: with the consider mask off, the three groups (am 3 rows, baro 1, GNSS 3) in sequence
%      equal E3X_STEP's single batch update (<= 1e-10), for every combination of baro / GNSS present
%   R  adapted R applied: IAE-R with full windows equals E3X_STEP carrying the windows' R per row (swapped rows or groups
%      would differ); VB with one iteration likewise with R = rho beta / (0.5 + rho alpha)
%   G  three groups on a hover with a planted baro-only excess: the baro group adapts on its own (its R tracks the planted
%      variance, its window counts baro epochs only), the am and GNSS rows stay at their own planted levels
%   P  2D parity at tilt 0: level hover, still air, white accelerometer noise: AKF_EKF_STEP (2D) and AKF3_STEP recover the
%      same variance (each within 20 % of the planted one, and within 10 % of each other)
%   F  the flyers 'iaer' / 'vb' in the scripted short mission of test_p3n_mission: kind akf3, group counts, calibration applied
% Seeds: dev block 92801-92850 (S5 unit and mechanics checks only), this file takes 92836-92839 (92839 step inputs, 92838
% kernels, 92837 hover G and the mission F, 92836 2D parity). Values marked TEST ONLY are test settings, not mission values.
% No flight on GitHub.
root = add_project_paths();
for d = {'wpr', 'wpn', 'p3d', 'p2'}
    addpath(fullfile(root, 'experiments', d{1}));
end
p = params_default();
c = sk8_px4_params(p);
pw = wpn_sk8px4(p, wpr_params(p), c, 'WORST');
p3 = p3_sk8px4(p3_params(pw), c);
n3 = p3n_params(pw, p3);
n3e = n3.e3x;                               % the estimator side gets only this substruct
em = e3x_model(pw, c, p3, [0.3; -0.5; 0.8], [0.2; -0.1], [6; 3; 0], 1.5, n3e);
ix = em.ix;
a0 = akf_params();
ge = em.gnss_every;
be = em.baro_every;
dt = em.dt;
assert(strcmp(em.kd_meas, 'schmidt'));
Ram0 = diag([em.R_acc(:); em.R_head]);

% Step inputs (TEST ONLY values) shared by K, B and R; in the preamble because every %% section runs alone under runtests
% (bug L14); rs goes on into R.
rs = rand_stream(92839);
acc0 = [0.3; -0.2; -p.g];
head0 = 0.3;
zb0 = 0.5;
zg0 = [1; 2; -3];
[x0, P0] = e3x_init(acc0, head0, zb0, zg0, em);
x0(ix.nv) = x0(ix.nv) + 0.3*stream_randn(rs, 3, 1);
gyro = [0.01; -0.02; 0.05];
acc = [0.4; -0.1; -p.g];
head = 0.35;
zb = 0.55;
zg = zg0 + [0.4; -0.3; 0.2];
em2 = em;
em2.ix.consider = [];                        % the consider mask off (TEST ONLY: sequential = batch needs it)
dx_ = @(a, b) max(abs(a(:) - b(:)));

%% S settings
for nm = {'iaer', 'vb'}
    s = akf3_settings(nm{1}, a0, em);
    assert(strcmp(s.mode, nm{1}) && s.N_am == a0.iae_N && s.N_b == a0.iae_N && s.N_g == a0.iae_N);
    assert(s.rho_am == a0.vb_rho && s.rho_b == a0.vb_rho && s.rho_g == a0.vb_rho);
    assert(s.n_iter == a0.vb_n_iter && s.alpha0 == a0.vb_alpha0);
    st = akf3_settings([nm{1} 't'], a0, em);
    assert(strcmp(st.mode, nm{1}));
    assert(st.N_am*dt/a0.iae_T > 0.9999 && st.N_am*dt/a0.iae_T < 1.0001);             % 20 s at the accelerometer rate
    assert(abs(st.N_b*be*dt - a0.iae_T) <= be*dt/2 && abs(st.N_g*ge*dt - a0.iae_T) <= ge*dt/2);   % 20 s at the baro / GNSS rate
    assert(abs(st.rho_g - st.rho_am^ge) < 1e-12 && abs(st.rho_b - st.rho_am^be) < 1e-12);       % the same memory in time
    assert(abs(st.rho_am - a0.vb_rho^(dt/a0.vb_dt_src)) < 1e-15);
end
% the memory scale of akf_memory enters through the settings of the caller
am2 = akf_memory(a0, 2);
s2 = akf3_settings('iaer', am2, em);
assert(s2.N_am == 2*a0.iae_N && abs((1 - s2.rho_am) - (1 - a0.vb_rho)/2) < 1e-15);
fprintf('test_akf3 S: epochs N %d / %d / %d; seconds N %d / %d / %d (am / baro / GNSS), rho_g %.6f\n', ...
    s.N_am, s.N_b, s.N_g, st.N_am, st.N_b, st.N_g, st.rho_g);
error_id = '';
try
    akf3_settings('iaeq', a0, em);
catch err
    error_id = err.identifier;
end
assert(strcmp(error_id, 'akf3_settings:name'));

%% K adaptation not yet active
for md = {'iaer', 'vb'}
    s = akf3_settings(md{1}, a0, em);
    tol = 1e-10;
    if strcmp(md{1}, 'vb')
        s.alpha0 = 1e12;                     % TEST ONLY: a prior of near-infinite weight keeps R at its default (as test_akf.m)
        tol = 1e-9;
    end
    A = akf3_init(s, Ram0, em.R_baro, em.R_gnss, ix.n);
    [xa, Pa, A1, ia] = akf3_step(x0, P0, gyro, acc, head, [], [], em, A);
    [xe, Pe] = e3x_step(x0, P0, gyro, acc, head, [], [], em);
    assert(dx_(xa, xe) <= tol && dx_(Pa, Pe) <= tol, [md{1} ': am only equals e3x_step']);
    assert(A1.am.n == 1 && A1.b.n == 0 && A1.g.n == 0);
    assert(isfield(ia, 'Q') && isfield(ia, 'x_pred') && isfield(ia, 'P_pred') && isfield(ia, 'R_am'));
    % the three groups with the real consider mask, no window full yet: sequential = batch (the follow-up of the director)
    [xa, Pa] = akf3_step(x0, P0, gyro, acc, head, zb, zg, em, A);
    [xe, Pe] = e3x_step(x0, P0, gyro, acc, head, zb, zg, em);
    assert(dx_(xa, xe) <= tol && dx_(Pa, Pe) <= tol, [md{1} ': am + baro + GNSS with the consider mask equals e3x_step']);
    fprintf('test_akf3 K %s: am only equal; with baro + GNSS and the real consider mask |dx| %.2e |dP| %.2e (asserted <= %g)\n', ...
        md{1}, dx_(xa, xe), dx_(Pa, Pe), tol);
end

%% Q kernels on a planted residual series
rk = rand_stream(92838);
nq = 5;
mq = 2;
Hq = [1 0.5 0 0 0.2; 0 0.3 1 -0.4 0];            % TEST ONLY: a 2-row observation of 5 states
R0q = diag([0.4; 1.5]);                           % TEST ONLY: the default R of the group
sv = [0.5; 2];                                    % TEST ONLY: planted residual std per row, distinct from R0q
Pq0 = 1e-2*eye(nq);                               % TEST ONLY
ne = 1500;
Zq = stream_randn(rk, mq, ne);
resq = sv.*Zq;
keepq = [1; 1; 0; 1; 1];                          % TEST ONLY: one consider state
Nq = 40;
Kf = @(P, H, Rm) P*H.'/(H*P*H.' + Rm);
Jo = @(P, K, H, Rm) (eye(nq) - K*H)*P*(eye(nq) - K*H).' + K*Rm*K.';
% (a) kernel 'kf' alone: Joseph form with the consider mask
[dxk, Pk] = akf3_group_update('kf', Pq0, resq(:, 1), Hq, R0q, keepq);
Kk = Kf(Pq0, Hq, R0q).*keepq;
Pr = Jo(Pq0, Kk, Hq, R0q);
assert(dx_(dxk, Kk*resq(:, 1)) <= 1e-14 && dx_(Pk, (Pr + Pr.')/2) <= 1e-14 && all(dxk(3) == 0));
% (b) IAE-R
s = struct('mode', 'iaer', 'N_am', Nq, 'N_b', Nq, 'N_g', Nq, 'rho_am', 1, 'rho_b', 1, 'rho_g', 1, 'n_iter', 2, 'alpha0', 1);
A = akf3_init(s, R0q, 1, eye(3), nq);
B = A.am;
assert(isequal(size(B.buf), [mq Nq]) && B.n == 0 && isequal(B.R, diag(R0q)));
Pa = Pq0;
Pb = Pq0;
RR = zeros(mq, ne);
Rref = diag(R0q);
mx = 0;
Rtr = zeros(mq, 0);              % R over the second half: the mean of a window of N = 40 squares has a 22 % scatter, so a
                                 % snapshot cannot be held to 20 %; the mean of the second half (about 19 independent windows) can
for k = 1:ne
    Rm = R0q;
    if k - 1 >= Nq
        Rm = diag(Rref);
    end
    K = Kf(Pb, Hq, Rm).*keepq;
    dxr = K*resq(:, k);
    Pb = Jo(Pb, K, Hq, Rm);
    Pb = (Pb + Pb.')/2;
    RR(:, k) = (resq(:, k) - Hq*dxr).^2;
    if k >= Nq
        Rref = mean(RR(:, k - Nq + 1:k), 2) + diag(Hq*Pb*Hq.');
    end
    [dxa, Pa, B] = akf3_group_update('group', 'iaer', Pa, resq(:, k), Hq, R0q, keepq, B, s.n_iter);
    mx = max([mx, dx_(dxa, dxr), dx_(Pa, Pb), dx_(B.R, Rref)*(k >= Nq)]);
    if k > ne/2
        Rtr(:, end + 1) = B.R;
    end
end
Rtr_i = mean(Rtr, 2);
assert(mx <= 1e-12, sprintf('iaer kernel vs reference %.2e', mx));
assert(B.n == ne && all(abs(Rtr_i./sv.^2 - 1) < 0.2), sprintf('iaer R %.3f %.3f', Rtr_i));
fprintf('test_akf3 Q iaer: kernel vs reference %.1e; mean R of the second half %.3f %.3f vs planted %.3f %.3f\n', mx, Rtr_i, sv.^2);
% (c) VB-AKF: per epoch alpha = 0.5 + rho alpha, beta- = rho beta, n_iter fixed-point iterations
rho = 1 - 1/Nq;
sb = struct('mode', 'vb', 'N_am', Nq, 'N_b', Nq, 'N_g', Nq, 'rho_am', rho, 'rho_b', rho, 'rho_g', rho, 'n_iter', 2, 'alpha0', 1);
A = akf3_init(sb, R0q, 1, eye(3), nq);
B = A.am;
assert(B.rho == rho && isequal(B.al, ones(mq, 1)) && isequal(B.be, diag(R0q)) && B.n == 0);
Pa = Pq0;
Pb = Pq0;
alr = ones(mq, 1);
ber = diag(R0q);
mx = 0;
Rtr = zeros(mq, 0);
for k = 1:ne
    al = 0.5 + rho*alr;
    bm = rho*ber;
    bi = bm;
    for it = 1:sb.n_iter
        Rm = diag(bi./al);
        K = Kf(Pb, Hq, Rm).*keepq;
        dxr = K*resq(:, k);
        Pn = Jo(Pb, K, Hq, Rm);
        Pn = (Pn + Pn.')/2;
        bi = bm + ((resq(:, k) - Hq*dxr).^2 + diag(Hq*Pn*Hq.'))/2;
    end
    alr = al;
    ber = bi;
    Pb = Pn;
    [dxa, Pa, B] = akf3_group_update('group', 'vb', Pa, resq(:, k), Hq, R0q, keepq, B, sb.n_iter);
    mx = max([mx, dx_(dxa, dxr), dx_(Pa, Pb), dx_(B.al, alr), dx_(B.be, ber)]);
    if k > ne/2
        Rtr(:, end + 1) = B.be./B.al;
    end
end
Rtr_i = mean(Rtr, 2);
assert(mx <= 1e-12, sprintf('vb kernel vs reference %.2e', mx));
assert(all(abs(Rtr_i./sv.^2 - 1) < 0.2), sprintf('vb R %.3f %.3f', Rtr_i));
fprintf('test_akf3 Q vb: kernel vs reference %.1e; mean R of the second half %.3f %.3f vs planted %.3f %.3f\n', mx, Rtr_i, sv.^2);
% (d) circular buffer: the running sum equals the sum of the last N pushed vectors, at every step across the wraps
W = struct('N', 7, 'n', 0, 'i', 0, 's', zeros(2, 1), 'buf', zeros(2, 7));
vv = stream_randn(rk, 2, 40);
mx = 0;
for k = 1:40
    W = akf3_group_update('push', W, vv(:, k));
    mx = max(mx, dx_(W.s, sum(vv(:, max(1, k - 6):k), 2)));
end
assert(mx <= 1e-12 && W.n == 40);
error_id = '';
try
    akf3_group_update('group', 'iaeq', Pq0, resq(:, 1), Hq, R0q, [], B, 2);
catch err
    error_id = err.identifier;
end
assert(strcmp(error_id, 'akf3_group_update:mode'));

%% B non-adaptive sequential = batch (the consider mask off)
mxs = 0;
for md = {'iaer', 'vb'}
    s = akf3_settings(md{1}, a0, em2);
    tol = 1e-10;
    if strcmp(md{1}, 'vb')
        s.alpha0 = 1e12;
        tol = 1e-9;
    end
    for cs = {{[], []}, {zb, []}, {[], zg}, {zb, zg}}
        A = akf3_init(s, Ram0, em2.R_baro, em2.R_gnss, ix.n);
        [xa, Pa] = akf3_step(x0, P0, gyro, acc, head, cs{1}{1}, cs{1}{2}, em2, A);
        [xe, Pe] = e3x_step(x0, P0, gyro, acc, head, cs{1}{1}, cs{1}{2}, em2);
        mxs = max([mxs, dx_(xa, xe)/tol, dx_(Pa, Pe)/tol]);
        assert(dx_(xa, xe) <= tol && dx_(Pa, Pe) <= tol, sprintf('%s: batch vs sequential', md{1}));
    end
end
fprintf('test_akf3 B: sequential = batch for all 4 combinations of baro / GNSS, worst %.2f of the tolerance\n', mxs);

%% R adapted R applied (windows full)
sw = struct('mode', 'iaer', 'N_am', 3, 'N_b', 2, 'N_g', 2, 'rho_am', 0.9, 'rho_b', 0.9, 'rho_g', 0.9, 'n_iter', 1, 'alpha0', 1);   % TEST ONLY windows
A = akf3_init(sw, Ram0, em2.R_baro, em2.R_gnss, ix.n);
x = x0;
P = P0;
for k = 1:6
    z1 = zb + 0.3*stream_randn(rs, 1, 1);
    z2 = zg + [0.5; 0.8; 1.2].*stream_randn(rs, 3, 1);
    [x, P, A] = akf3_step(x, P, gyro, acc + [0.2*stream_randn(rs, 2, 1); 0], head, z1, z2, em2, A);
end
assert(A.am.n >= A.am.N && A.b.n >= A.b.N && A.g.n >= A.g.N);
emR = em2;
emR.R_acc = A.am.R(1:2);
emR.R_head = A.am.R(3);
emR.R_baro = A.b.R;
emR.R_gnss = diag(A.g.R);
assert(all(abs(diff([A.am.R(1:2); A.b.R; A.g.R(:)])) > 0), 'the windows hold distinct R values (the test is informative)');
[xa, Pa] = akf3_step(x, P, gyro, acc, head, zb, zg, em2, A);
[xe, Pe] = e3x_step(x, P, gyro, acc, head, zb, zg, emR);
assert(dx_(xa, xe) <= 1e-10 && dx_(Pa, Pe) <= 1e-10, 'iaer: the adapted R of each group and row is the one applied');
% the default R would differ (the test is informative)
[xd, ~] = e3x_step(x, P, gyro, acc, head, zb, zg, em2);
assert(dx_(xd, xe) > 1e-6);
fprintf('test_akf3 R iaer: |dx| vs e3x_step carrying the window R %.2e (default R would differ by %.2e)\n', dx_(xa, xe), dx_(xd, xe));
% VB with one iteration: R = rho beta / (0.5 + rho alpha), known before the step
sv1 = sw;
sv1.mode = 'vb';
A = akf3_init(sv1, Ram0, em2.R_baro, em2.R_gnss, ix.n);
x = x0;
P = P0;
for k = 1:4
    [x, P, A] = akf3_step(x, P, gyro, acc + [0.2*stream_randn(rs, 2, 1); 0], head, zb + 0.3*stream_randn(rs, 1, 1), ...
        zg + [0.5; 0.8; 1.2].*stream_randn(rs, 3, 1), em2, A);
end
Rn = @(B) (B.rho*B.be)./(0.5 + B.rho*B.al);
emR = em2;
emR.R_acc = Rn(A.am);
emR.R_acc = emR.R_acc(1:2);
r3 = Rn(A.am);
emR.R_head = r3(3);
emR.R_baro = Rn(A.b);
emR.R_gnss = diag(Rn(A.g));
[xa, Pa] = akf3_step(x, P, gyro, acc, head, zb, zg, em2, A);
[xe, Pe] = e3x_step(x, P, gyro, acc, head, zb, zg, emR);
assert(dx_(xa, xe) <= 1e-10 && dx_(Pa, Pe) <= 1e-10, 'vb: the group R is the one applied');
fprintf('test_akf3 R vb: |dx| %.2e |dP| %.2e\n', dx_(xa, xe), dx_(Pa, Pe));

%% G three groups on a hover, baro-only excess
rg = rand_stream(92837);
nk = 3000;
Zs = stream_randn(rg, 8, nk);                    % acc x, y; heading; GNSS x, y, z; baro; spare
fb = 5;                                          % TEST ONLY: planted baro noise std = fb x the model's
fm = [1; 2; 0.5; 1; 2; 4];                      % TEST ONLY: planted std of acc x, y, heading, GNSS x, y, z relative to the model's, distinct per
                                                 % row so that a row or group mapped to another's R is outside the accepted band
sgn = [fm(1:3); fm(4:6)].*[sqrt(em.R_acc(:)); sqrt(em.R_head); sqrt(diag(em.R_gnss))];
sgn = [sgn; fb*sqrt(em.R_baro)];
for md = {'iaer', 'vb'}
    s = struct('mode', md{1}, 'N_am', 200, 'N_b', 40, 'N_g', 20, 'rho_am', 1 - 1/200, 'rho_b', 1 - 1/40, 'rho_g', 1 - 1/20, ...
        'n_iter', 2, 'alpha0', 1);                % TEST ONLY windows: the epochs of N_b, N_g fill within the run
    A = akf3_init(s, Ram0, em.R_baro, em.R_gnss, ix.n);
    [xk, Pk] = e3x_init([0; 0; -p.g], 0, 0, [0; 0; 0], em);
    Rtr = zeros(7, 0);
    for k = 1:nk
        zbk = [];
        zgk = [];
        if mod(k, be) == 0
            zbk = sgn(7)*Zs(7, k);
        end
        if mod(k, ge) == 0
            zgk = sgn(4:6).*Zs(4:6, k);
        end
        [xk, Pk, A] = akf3_step(xk, Pk, [0; 0; 0], [sgn(1:2).*Zs(1:2, k); -p.g], sgn(3)*Zs(3, k), zbk, zgk, em, A);
        if k > nk/2
            if strcmp(md{1}, 'iaer')
                Rtr(:, end + 1) = [A.am.R; A.b.R; A.g.R];
            else
                Rtr(:, end + 1) = [A.am.be./A.am.al; A.b.be/A.b.al; A.g.be./A.g.al];
            end
        end
    end
    Rm = mean(Rtr, 2);
    Rpl = [fm(1:3).^2.*[em.R_acc(:); em.R_head]; fb^2*em.R_baro; fm(4:6).^2.*diag(em.R_gnss)];
    ratio = Rm./Rpl;
    fprintf('test_akf3 G %s: R/planted am [%.2f %.2f %.2f], baro %.2f, GNSS [%.2f %.2f %.2f] (planted baro %gx the model variance); epochs am %d baro %d GNSS %d\n', ...
        md{1}, ratio(1:3), ratio(4), ratio(5:7), fb^2, A.am.n, A.b.n, A.g.n);
    assert(ratio(4) > 0.6 && ratio(4) < 1.6, 'the baro group tracks its own planted variance');
    assert(all(ratio([1:3 5:7]) > 0.4) && all(ratio([1:3 5:7]) < 2.5), 'the other groups stay at their own planted levels');
    assert(Rm(4) > 5*em.R_baro, 'the baro excess is in the baro R');   % the others are held to their own planted levels above (no leak)
    assert(A.am.n == nk && A.b.n == floor(nk/be) && A.g.n == floor(nk/ge), 'each group counts its own epochs');
end

%% P 2D parity at tilt 0
for d = {'wpr', 'wpn'}
    addpath(fullfile(root, 'experiments', d{1}));
end
n2 = wpn_params(p);
c0 = sk8_px4_params(p);
oe = wpn_e0_std(struct('methods', {{'N2'}}, 'drag_u', NaN), c0, n2);
w2 = wpr_params(p);
em2d = wpr_model(p, w2, zeros(2, 1), zeros(2, 1));
o = wps_ekf_consts_aug(em2d, struct('qc', 0, 'mag3', false), oe.e0_aug);
o.keep = ones(o.n, 1);
o.keep([o.ix_sa, o.ix_sg]) = 0;
sa = 2*sqrt(max([o.Ram([1 5]), em.R_acc(:).']));    % TEST ONLY: 4 x the larger default, so the default is informative in both
assert(all(o.Ram([1 5]) < 0.5*sa^2) && all(em.R_acc(:) < 0.5*sa^2));
np = 6000;
Zp = stream_randn(rand_stream(92836), 2, np);
xs = zeros(o.n, 1);
xs(22:23) = 1;
Np = 2000;                                       % TEST ONLY: as test_akf.m
Rp = zeros(2, 2);
for im = 1:2
    mdn = {'iaer', 'vb'};
    md = mdn{im};
    s2 = struct('mode', md, 'N_am', Np, 'N_g', Np, 'N_q', 40, 'rho_am', 1 - 1/Np, 'rho_g', 1, 'n_iter', 2, 'alpha0', 1);
    A2 = akf_init(s2, o.Ram, em2d.R_gnss, o.n);
    x2 = xs;
    P2 = 1e-2*eye(o.n);
    s3 = struct('mode', md, 'N_am', Np, 'N_b', Np, 'N_g', Np, 'rho_am', 1 - 1/Np, 'rho_b', 1, 'rho_g', 1, 'n_iter', 2, 'alpha0', 1);
    A3 = akf3_init(s3, Ram0, em.R_baro, em.R_gnss, ix.n);
    [x3, P3] = e3x_init([0; 0; -p.g], 0, 0, [0; 0; 0], em);
    for k = 1:np
        ak = -em2d.g*xs(5:6) + sa*Zp(:, k);
        [x2, P2, A2] = akf_ekf_step(x2, P2, [0; 0; 0], ak, 0, [], em2d, o, A2);
        [x3, P3, A3] = akf3_step(x3, P3, [0; 0; 0], [ak; -p.g], 0, [], [], em, A3);
    end
    if im == 1
        R2 = A2.am.R(1:2);
        R3 = A3.am.R(1:2);
    else
        R2 = A2.am.be(1:2)./A2.am.al(1:2);
        R3 = A3.am.be(1:2)./A3.am.al(1:2);
    end
    fprintf('test_akf3 P %s: R/sa^2 2D [%.3f %.3f], 3D [%.3f %.3f]\n', md, R2/sa^2, R3/sa^2);
    assert(all(abs(R2/sa^2 - 1) < 0.2) && all(abs(R3/sa^2 - 1) < 0.2), [md ': both recover the planted variance']);
    assert(all(abs(R3./R2 - 1) < 0.1), [md ': 3D and 2D agree']);
end

%% F the flyers iaer and vb in the scripted short mission
mp = p3_mission_params(pw, p3);
seed = 92837;
wind = struct('mean', [-2; 1; 0], 'sigma_u', 0.5);
cfg = struct('mode', 'flyer', 'c', c, 'T_draw', 140, 'wind', wind, 'wind_nom', struct('mean', [-2; 1; 0], 'sigma', 0.5), ...
    't_loss', 14.013, 'cal_sweep', 0, 'pre_fig8', false, 'traj', struct('t_start', 2, 't_stop', 6), ...   % TEST ONLY: as test_p3n_mission 4
    'mis', struct('Tfwd', 5, 'loops', [1 1], 'horizon', 10, 'back', 10, 'cal_tail', 2, 'f8_amp', 2));     % TEST ONLY
C0 = struct('p', pw, 'p3', p3, 'mp', mp, 'n3', n3, 'seg', [], 'cfg', cfg);
for fn = {'iaer', 'vbt'}
    fc = p3n_flyers(fn{1}, pw, p3);
    assert(strcmp(fc.kind, 'akf3') && strcmp(fc.path, 'nm') && strcmp(fc.em.kd_meas, 'schmidt'));
    assert(~fc.post.e2 && ~fc.post.gust_update && ~fc.post.noise_adapt && fc.post.cal && ~fc.post.cal_pre && strcmp(fc.post.cal_wind, 'filter'));
    R = p3n_mission(C0, seed, fn{1});
    F = R.S.F;
    assert(R.regained && R.entered && strcmp(F.kind, 'akf3') && ~isempty(F.post));
    ge_ = F.em.gnss_every;
    be_ = F.em.baro_every;
    assert(F.A.am.n == F.k);
    lg = p3n_flyer_log(F);
    assert(isstruct(lg.akf) && strcmp(lg.akf.mode, F.A.mode) && numel(lg.akf.R_am) == 3 && numel(lg.akf.R_g) == 3 && isscalar(lg.akf.R_b));
    assert(all(lg.akf.R_am > 0) && all(lg.akf.R_g > 0) && lg.akf.R_b > 0);
    po = F.post;
    nav = p3n_flyer_nav(F);
    assert(isequal(size(nav.R), [3 3]) && all(isfinite(nav.p)));
    assert(isequal(F.em.D2, F.em.dm.D2) && po.cal_pd);
    fprintf('test_akf3 F %s: kind %s, steps %d, epochs am %d baro %d GNSS %d; cal ok %d; R_am [%.3g %.3g %.3g]\n', ...
        fn{1}, F.kind, F.k, F.A.am.n, F.A.b.n, F.A.g.n, po.cal.ok, lg.akf.R_am);
    assert(F.A.b.n > 0 && F.A.g.n > 0 && F.A.b.n <= ceil(F.k/be_) && F.A.g.n <= ceil(F.k/ge_));
end
disp('test_akf3: pass');
