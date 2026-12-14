% TEST_E3G_POST Stage S5, ticket T-Q (horizontal part): E3_AIR_VELOCITY, E3G_POST, E3G_CAL_APPLY (S5_design.md Section 7 Q).
%   AV   E3_AIR_VELOCITY with vbz = 0 equals E2_AIR_VELOCITY (50 random inputs, <= 1e-10); it recovers a planted 3D airspeed
%   PAR  at zero tilt and zero vertical velocity E3G_POST's samples (e2_t, e2_W, Uc, Ac, Tc) equal E1G_POST's on the same synthetic
%        block data (<= 1e-10), and so does the calibration trigger and the law update written to em
%   TILT with tilt (15 deg), a vertical ground speed and a planted wind, the E2 sample recovers the wind (the 3D airspeed
%        R_hat' (u - [w; 0]) and the GNSS velocity rotation are used)
%   APPLY the law update (e2_apply true) writes em.sig_h, tau_h, q_wbar floored as E1G_POST; with e2_apply false it leaves them
%   OFF  nothing accumulates from k_loss on
%   CAL  E3G_CAL_APPLY maps the calibration form to em.dm (em.D2 stays equal), restarts kd 1 with sig_rel, clears the cross terms
% Random draws: dev block 92801-92850 (S5 unit and mechanics checks only), this file takes 92844 downward (92841-92844). No flight.
root = add_project_paths();
for d = {'wpr', 'wpn', 'p2', 'p3d'}
    addpath(fullfile(root, 'experiments', d{1}));
end
p = params_default();
c = sk8_px4_params(p);
pw = wpn_sk8px4(p, wpr_params(p), c, 'WORST');
p3 = p3_sk8px4(p3_params(pw), c);
n3 = p3n_params(pw, p3);
em0 = e3x_model(pw, c, p3, [0.3; -0.5; 0.8], [0.2; -0.1], [6; 3; 0], 1.5, n3.e3x);
ix = em0.ix;
sh = numel(ix.nq) - numel(ix.th);
g0 = e1g_params(pw, wpr_params(pw));
dt = em0.dt;
ge = em0.gnss_every;
% The synthetic block data of PAR, shared by PAR, APPLY and OFF (every %% section runs alone under runtests, bug L14); k_loss
% is Inf in PAR and APPLY (OFF sets its own).
rs = rand_stream(92843);
nk = 14000;                                    % 70 s at 200 Hz
g = g0;
g.e2 = true; g.e2_obs = true; g.cal = true; g.cal_pre = false; g.cal_method = 'sm'; g.cal_wind = 'filter';
g.t0 = 2;                                      % TEST ONLY [s]: the window starts early so that 70 s hold a law update
g.cal_post = [30, 34];                        % TEST ONLY [s]: a short calibration window (20 fixes: too few to fit) that closes inside the 70 s
g.s_nom2 = g.acc_nd^2/dt;                     % nominal white variance of the datasheet (set by E3G_POST_INIT in the flyer)
D2 = em0.dm.D2(1:2, 1:2);
k_loss = Inf;
tt = (1:nk)*dt;
psi = 0.4*sin(2*pi*tt/37);
vg = [4*cos(2*pi*tt/23); 3*sin(2*pi*tt/31)];
wb = [5; -1] + 0.5*[sin(2*pi*tt/90); cos(2*pi*tt/110)];
wgs = 0.8*[sin(2*pi*tt/13 + 1); cos(2*pi*tt/17)] + 0.2*[sin(2*pi*tt/5); cos(2*pi*tt/7)];
ba = [0.04; -0.02];
kdv = [1.05; 0.95];
acc2 = zeros(2, nk);
for i = 1:nk
    Rz = [cos(psi(i)) -sin(psi(i)); sin(psi(i)) cos(psi(i))];
    v = Rz.'*(vg(:, i) - wb(:, i) - wgs(:, i));
    acc2(:, i) = -(D2*diag(kdv)*(norm(v)*v))/em0.m + ba + 0.05*stream_randn(rs, 2, 1);
end
zvn = vg + 0.05*stream_randn(rs, 2, nk);

%% AV: E3_AIR_VELOCITY
rs = rand_stream(92844);
dm = em0.dm;
dm.D1 = diag([0.3 0.25 0.3]);                  % TEST ONLY: a mixed law
dm.d0 = [0.02; -0.01; 0];                      % TEST ONLY
dmq = em0.dm;
emax = 0;
for i = 1:50
    kd = 1 + 0.1*stream_randn(rs, 3, 1);
    f = [2; -1.5].*(0.3 + stream_rand(rs, 1, 1)) + 0.3*stream_randn(rs, 2, 1);
    va0 = [];
    if mod(i, 2) == 0
        va0 = [4; -3] + stream_randn(rs, 2, 1);
    end
    a2 = e2_air_velocity(f, dm, em0.m, kd(1:2), va0, g0);
    a3 = e3_air_velocity(f, dm, em0.m, kd, 0, va0, g0);
    emax = max(emax, max(abs(a2 - a3)));
end
fprintf('test_e3g_post AV: max |e3 - e2| with vbz = 0: %.2e\n', emax);
assert(emax <= 1e-10);
% planted 3D airspeed: vb = [vx; vy; vz], f = the x, y drag of E3X_DRAG / m
errv = 0;
for i = 1:20
    vb = [6; -2; 0] + 2*stream_randn(rs, 3, 1);
    kd = 1 + 0.1*stream_randn(rs, 3, 1);
    fd = e3x_drag(vb, eye(3), zeros(3, 1), dm, kd, em0.jac_floor);
    va = e3_air_velocity(fd(1:2)/em0.m, dm, em0.m, kd, vb(3), [], g0);
    errv = max(errv, max(abs(va - vb(1:2))));
end
fprintf('test_e3g_post AV: planted 3D airspeed error %.2e\n', errv);
assert(errv <= 1e-8);

%% PAR: zero tilt, zero vertical velocity: E3G_POST equals E1G_POST
E2d = struct('g', g, 'oc', struct('Qd', zeros(23), 'Phi0', eye(23)), 'dn', [0; 0], 'sv', [0; 0], 'sb', [0; 0], 'ns', 0, ...
    'as', [0; 0], 'nb', 0, 'kf', NaN, 'uf', [NaN; NaN], 'T', zeros(1, 0), 'U', zeros(2, 0), 'A', zeros(2, 0), 's', NaN, ...
    'abst', false, 'tu', -Inf, 'em', struct('drag', struct('d0', zeros(2, 1), 'D1', zeros(2), 'D2', D2), 'm', em0.m, ...
    'gust_a', 0, 'gust_tau', 0), 'cal', [], 'cal_new', false, 'Uc', zeros(2, 0), 'Pc', zeros(1, 0), 'Ac', zeros(2, 0), ...
    'Wc', zeros(2, 0), 'Tc', zeros(1, 0), 'wf', [NaN; NaN], 'e2_t', zeros(1, 0), 'e2_W', zeros(2, 0), 'e2_Va', zeros(2, 0), ...
    'e2_F', zeros(2, 0), 'e2_U', zeros(2, 0), 'e2_P', zeros(1, 0), 'e2_tl', -Inf, 'e2_law', [], 'e2_va', [NaN; NaN], ...
    'un', [NaN; NaN], 'pf', NaN, 'Tg', NaN);
E3d = e3g_post_init(g, em0);
em = em0;
for k = 1:nk
    x2 = zeros(23, 1);
    x2(3:4) = vg(:, k); x2(7) = psi(k); x2(8:9) = ba; x2(13:14) = wb(:, k); x2(15:16) = wgs(:, k); x2(22:23) = kdv;
    x3 = zeros(40, 1);
    x3(ix.nv) = [vg(:, k); 0];
    x3(ix.nq) = [cos(psi(k)/2); 0; 0; sin(psi(k)/2)];
    x3(ix.ba + sh) = [ba; 0];
    x3(ix.wbar + sh) = wb(:, k);
    x3(ix.wg + sh) = [wgs(:, k); 0];
    x3(ix.kd + sh) = [kdv; 1];
    zv2 = [NaN; NaN];
    zv3 = [NaN; NaN; NaN];
    if mod(k, ge) == 0
        zv2 = zvn(:, k);
        zv3 = [zvn(:, k); 0];
    end
    E2d = e1g_post(E2d, x2, acc2(:, k), zv2, k, k_loss, ge, dt, 10);
    [E3d, em] = e3g_post(E3d, x3, [acc2(:, k); -p.g], zv3, k, k_loss, ge, dt, em);
end
n2 = numel(E2d.e2_t);
assert(n2 >= 30 && numel(E3d.e2_t) == n2 && size(E2d.Uc, 2) >= 15);
d_t = max(abs(E3d.e2_t - E2d.e2_t));
d_w = max(max(abs(E3d.e2_W - E2d.e2_W)));
d_u = max(max(abs(E3d.Uc(1:2, :) - E2d.Uc)));
d_a = max(max(abs(E3d.Ac - E2d.Ac)));
d_c = max(abs(E3d.Tc - E2d.Tc));
d_wc = max(max(abs(E3d.Wc - E2d.Wc)));          % the filter's own wind at the fixes (cal_wind 'filter')
fprintf('test_e3g_post PAR: %d e2 samples, %d calibration blocks; |dt| %.1e |dW| %.1e |dUc| %.1e |dAc| %.1e |dTc| %.1e |dWc| %.1e\n', n2, size(E2d.Uc, 2), d_t, d_w, d_u, d_a, d_c, d_wc);
assert(all([d_t d_w d_u d_a d_c d_wc] <= 1e-10));
assert(size(E3d.Uc, 1) == 3 && all(E3d.Uc(3, :) == 0) && isequal(size(E3d.Rc), [3 3 size(E3d.Uc, 2)]));
% the law update: the same law, written to em as E1G_POST writes it to its process noise
assert(~isempty(E2d.e2_law) && ~isempty(E3d.e2_law));
dl = abs([E3d.e2_law.sig E3d.e2_law.T E3d.e2_law.q] - [E2d.e2_law.sig E2d.e2_law.T E2d.e2_law.q]);
assert(max(dl) <= 1e-10);
[~, s_g] = gauss_markov_coeffs(dt, E2d.e2_law.T, max(E2d.e2_law.sig, g.sig_floor));
assert(abs(em.sig_h*sqrt(1 - exp(-2*dt/em.tau_h)) - s_g) <= 1e-12);
assert(abs(em.tau_h - E2d.e2_law.T) <= 1e-12);
assert(abs(em.q_wbar - sqrt(E2d.oc.Qd(13, 13)/dt)) <= 1e-12);
assert(abs(em.sig_h - max(E2d.e2_law.sig, g.sig_floor)) <= 1e-10 && abs(em.q_wbar - max(E2d.e2_law.q, g.e2_qfloor)) <= 1e-10);
assert(em.sig_h == max(E3d.e2_law.sig, g.sig_floor) && em.q_wbar == max(E3d.e2_law.q, g.e2_qfloor));   % the floors, exactly
assert(em.sig_v == em0.sig_v && em.tau_v == em0.tau_v);     % the vertical slots are untouched (Q1)
fprintf('test_e3g_post PAR: law sig %.4f T %.3f q %.4f -> em.sig_h %.4f tau_h %.3f q_wbar %.4f\n', E3d.e2_law.sig, E3d.e2_law.T, E3d.e2_law.q, em.sig_h, em.tau_h, em.q_wbar);
% the calibration trigger (the window closes at 40 s with too few fixes: both report not ok, cal_new set)
assert(E2d.cal_new == E3d.cal_new && E3d.cal_new);
assert(E3d.cal.ok == E2d.cal.ok && E3d.cal.n == E2d.cal.n);
fprintf('test_e3g_post PAR: calibration trigger on %d fixes, ok %d (both)\n', E3d.cal.n, E3d.cal.ok);

%% APPLY: with e2_apply false the law is identified but em is left
g2 = g;
g2.e2_apply = false;
E3o = e3g_post_init(g2, em0);
emo = em0;
for k = 1:nk
    x3 = zeros(40, 1);
    x3(ix.nv) = [vg(:, k); 0];
    x3(ix.nq) = [cos(psi(k)/2); 0; 0; sin(psi(k)/2)];
    x3(ix.ba + sh) = [ba; 0];
    x3(ix.wbar + sh) = wb(:, k);
    x3(ix.wg + sh) = [wgs(:, k); 0];
    x3(ix.kd + sh) = [kdv; 1];
    zv3 = [NaN; NaN; NaN];
    if mod(k, ge) == 0
        zv3 = [zvn(:, k); 0];
    end
    [E3o, emo] = e3g_post(E3o, x3, [acc2(:, k); -p.g], zv3, k, k_loss, ge, dt, emo);
end
assert(~isempty(E3o.e2_law) && isequaln(emo, em0));

%% OFF: nothing accumulates from k_loss on
E3k = e3g_post_init(g, em0);
emk = em0;
k_loss = 6000;
for k = 1:nk
    x3 = zeros(40, 1);
    x3(ix.nv) = [vg(:, k); 0];
    x3(ix.nq) = [cos(psi(k)/2); 0; 0; sin(psi(k)/2)];
    x3(ix.ba + sh) = [ba; 0];
    x3(ix.wbar + sh) = wb(:, k);
    x3(ix.wg + sh) = [wgs(:, k); 0];
    x3(ix.kd + sh) = [kdv; 1];
    zv3 = [NaN; NaN; NaN];
    if mod(k, ge) == 0
        zv3 = [zvn(:, k); 0];
    end
    [E3k, emk] = e3g_post(E3k, x3, [acc2(:, k); -p.g], zv3, k, k_loss, ge, dt, emk);
    if k == k_loss - 1
        n_at = [numel(E3k.e2_t), size(E3k.Uc, 2), E3k.tu];
    end
end
assert(isequal([numel(E3k.e2_t), size(E3k.Uc, 2), E3k.tu], n_at) && E3k.e2_t(end) <= (k_loss - 1)*dt);
assert(~E3k.cal_new);

%% TILT: 15 deg tilt, vertical ground speed, planted wind (mean + gust): the sample recovers the total wind
rs = rand_stream(92842);
gt = g0;
gt.e2 = true; gt.e2_obs = true; gt.cal = false; gt.cal_pre = false; gt.t0 = 0;
Et = e3g_post_init(gt, em0);
emt = em0;
tilt = deg2rad(15);
Rt = [cos(0.7) -sin(0.7) 0; sin(0.7) cos(0.7) 0; 0 0 1]*[cos(tilt) 0 sin(tilt); 0 1 0; -sin(tilt) 0 cos(tilt)]*[1 0 0; 0 cos(tilt) -sin(tilt); 0 sin(tilt) cos(tilt)];
qt = rot2quat_hamilton(Rt);
wtrue = [4; -2];
wgt = [0.6; -0.4; 0.1];
vgt = [3; 1.5; 2.5];
kd_t = [1.1; 0.9; 1.0];
bat = [0.03; -0.05; 0.02];
vbt = Rt.'*(vgt - [wtrue; 0] - wgt);
fdt = e3x_drag(vgt, Rt, [wtrue; 0] + wgt, em0.dm, kd_t, em0.jac_floor);
ft = fdt(1:2)/em0.m + bat(1:2);
xt = zeros(40, 1);
xt(ix.nv) = vgt;
xt(ix.nq) = qt;
xt(ix.ba + sh) = bat;
xt(ix.wbar + sh) = wtrue;                      % the filter's own wind estimate (it gives the body z airspeed)
xt(ix.wg + sh) = wgt;
xt(ix.kd + sh) = kd_t;
xt(ix.nwz) = 0;
for k = 1:1000
    zv3 = [NaN; NaN; NaN];
    if mod(k, ge) == 0
        zv3 = vgt;
    end
    [Et, emt] = e3g_post(Et, xt, [ft; -p.g], zv3, k, Inf, ge, dt, emt);
end
assert(numel(Et.e2_t) >= 2);
wobs = wtrue + wgt(1:2);                        % the observed wind is the total horizontal wind (mean + gust)
errw = max(max(abs(Et.e2_W - wobs)));
fprintf('test_e3g_post TILT: %d samples, wind error %.2e (planted tilt %.0f deg, vbz %.2f m/s)\n', numel(Et.e2_t), errw, rad2deg(tilt), vbt(3));
assert(errw <= 1e-6 && abs(vbt(3)) > 0.5);

%% CAL: E3G_CAL_APPLY
x = zeros(40, 1);
x(ix.kd + sh) = [1.3; 0.7; 1.2];
P = eye(39);
P(ix.kd, ix.v) = 0.5;
P(ix.v, ix.kd) = 0.5;
for form = 'LQM'
    cl = struct('ok', true, 'form', form, 'c', [0.3; 0.25], 'sig_rel', [0.05; 0.08]);
    if form == 'M'
        cl.c = [0.2 0.006; 0.18 0.005];
    end
    [xa, Pa, ema] = e3g_cal_apply(x, P, em0, cl);
    assert(isequal(ema.D2, ema.dm.D2) && all(xa(ix.kd(1:2) + sh) == 1) && xa(ix.kd(3) + sh) == 1.2);
    assert(all(all(Pa(ix.kd(1:2), :) == Pa(:, ix.kd(1:2)).')) && Pa(ix.kd(1), ix.kd(1)) == 0.05^2 && Pa(ix.kd(2), ix.kd(2)) == 0.08^2);
    assert(all(Pa(ix.kd(1), [ix.v]) == 0) && Pa(ix.kd(3), ix.v(1)) == 0.5);
    switch form
        case 'L', assert(isequal(diag(ema.dm.D1(1:2, 1:2)), 0.3*[1; 0.25/0.3]*em0.m) || max(abs(diag(ema.dm.D1(1:2, 1:2)) - [0.3; 0.25]*em0.m)) < 1e-15);
                  assert(all(all(ema.dm.D2(1:2, 1:2) == 0)));
        case 'Q', assert(all(all(ema.dm.D1(1:2, 1:2) == 0)));
                  assert(max(abs(diag(ema.dm.D2(1:2, 1:2)) - [0.3; 0.25]*em0.m)) < 1e-15);
        otherwise, assert(max(abs(diag(ema.dm.D1(1:2, 1:2)) - [0.2; 0.18]*em0.m)) < 1e-15 && max(abs(diag(ema.dm.D2(1:2, 1:2)) - [0.006; 0.005]*em0.m)) < 1e-15);
    end
    assert(ema.dm.D2(3, 3) == em0.dm.D2(3, 3));
    [~, ~] = e3x_dyn(x, zeros(3, 1), [0; 0; -p.g], ema);      % the D2 consistency guard of E3X_DYN stays quiet
end
cl = struct('ok', false, 'form', '', 'c', [NaN; NaN], 'sig_rel', [NaN; NaN]);
[xb, Pb, emb] = e3g_cal_apply(x, P, em0, cl);
assert(isequaln(xb, x) && isequaln(Pb, P) && isequaln(emb, em0));
disp('test_e3g_post: pass');
