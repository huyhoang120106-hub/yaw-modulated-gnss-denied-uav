% TEST_E3G_REMAKE E2's samples are re-made with the CALIBRATED drag model (E3G_POST; PLAN_v5 E2; S6 dev diagnosis 2026-12-14).
%   Design (E3G_POST header, "re-made samples after a calibration"): the samples taken with the old drag model are re-made at the
%   first law update after the calibration, with the drag model the calibration gave. In the flyer (P3N_FLYER_STEP) the calibration
%   is computed inside E3G_POST at the first step after its window, the caller applies it (E3G_CAL_APPLY) only AFTER E3G_POST returns,
%   and the first law update after a window is due at that same step (no update runs inside the window). So a re-make that consumes
%   its flag at that step uses the OLD model: the stored samples keep the old model's error for good.
%   REM1  at the step where the calibration is new (E.cal_new true), the re-make waits: E.e2_remake stays true, the samples are kept
%   REM2  at the next law update, after the caller applied the calibration, the samples equal the planted wind to 1e-6 (the calibrated
%         model is the truth's) and E.e2_remake is false again
%   REM3  g.e2_reobs true (re-make at every update) is not affected: it re-makes at the cal step too
% Random draws: dev block 92801-92850 (S5 unit and mechanics checks only), this file takes 92845-92846. No flight.
root = add_project_paths();
for d = {'wpr', 'wpn', 'p2', 'p3d'}
    addpath(fullfile(root, 'experiments', d{1}));
end
p = params_default();
c = sk8_px4_params(p);
pw = wpn_sk8px4(p, wpr_params(p), c, 'WORST');
p3 = p3_sk8px4(p3_params(pw), c);
n3 = p3n_params(pw, p3);
em_new = e3x_model(pw, c, p3, [0.3; -0.5; 0.8], [0.2; -0.1], [6; 3; 0], 1.5, n3.e3x);   % the model the "calibration" gives = the truth's drag
ix = em_new.ix;
sh = numel(ix.nq) - numel(ix.th);
em_old = em_new;                                % the flyer's model before the calibration: D2 20 % low (TEST ONLY)
em_old.dm.D2 = 0.8*em_new.dm.D2;
em_old.D2 = em_old.dm.D2;
g = e1g_params(pw, wpr_params(pw));
g.e2 = true; g.e2_obs = true; g.cal = false; g.cal_pre = false; g.t0 = 0;
g.e2_reobs = false;
dt = em_new.dt;
ge = em_new.gnss_every;
g.a_n = exp(-dt/g.tau_n);
g.s_nom2 = g.acc_nd^2/dt;
nsmp = 400;
k_now = round(430/dt);                          % 430 s: past T_min, past tu + T_upd; not a block-end step
assert(mod(k_now - ge/2 + 1, ge) ~= 0);
x = zeros(40, 1);
x(ix.nq) = [1; 0; 0; 0];
x(ix.kd + sh) = 1;
rs = rand_stream(92845);
Wtrue = [4; -2] + 0.5*stream_randn(rs, 2, nsmp);        % planted horizontal wind at 1 Hz
Vg = [5; 1] + 2*stream_randn(rs, 2, nsmp);              % ground velocity, R = I, vbz = 0
ts = 1:nsmp;
F = zeros(2, nsmp);
Wold = zeros(2, nsmp);
va = [];
for i = 1:nsmp
    vA = Vg(:, i) - Wtrue(:, i);                        % true air velocity (body = NED)
    fd = e3x_drag([vA; 0], eye(3), zeros(3, 1), em_new.dm, ones(3, 1), em_new.jac_floor);
    F(:, i) = fd(1:2)/em_new.m;                         % the specific force the truth drag gives
    va = e3_air_velocity(F(:, i), em_old.dm, em_old.m, ones(3, 1), 0, [], g);
    Wold(:, i) = Vg(:, i) - va;                         % the sample the OLD model made
end
fn = {'e2_t', 'e2_W', 'e2_F', 'e2_U', 'e2_R', 'e2_Z', 'e2_va', 'cal_pd', 'cal_new', 'e2_remake', 'tu'};   % the sample store the flyer holds at the first step after the window
E0 = e3g_post_init(g, em_old);
E0.e2_t = ts;
E0.e2_W = Wold;
E0.e2_F = F;
E0.e2_U = [Vg; zeros(1, nsmp)];
E0.e2_R = repmat(reshape(eye(3), 9, 1), 1, nsmp);
E0.e2_Z = zeros(1, nsmp);
E0.e2_va = [NaN; NaN];
E0.cal_pd = true;
E0.cal_new = true;                              % the step where the calibration came out (the caller applies it after the return)
E0.e2_remake = true;
E0.tu = -Inf;
acc = zeros(3, 1);
zv = NaN(3, 1);

%% REM1: no re-make at the step of the calibration (the old model is still in em)
E1 = e3g_post_init(g, em_old);
for i = 1:numel(fn)
    E1.(fn{i}) = E0.(fn{i});
end
[E1, ~] = e3g_post(E1, x, acc, zv, k_now, Inf, ge, dt, em_old);
fprintf('test_e3g_remake REM1: e2_remake after the cal step %d (want 1), samples changed %.2e\n', E1.e2_remake, max(abs(E1.e2_W(:) - Wold(:))));
assert(E1.e2_remake, 'the re-make was consumed at the calibration step, with the old model');

%% REM2: at the next update the samples are re-made with the calibrated model
E2 = e3g_post_init(g, em_old);
for i = 1:numel(fn)
    E2.(fn{i}) = E0.(fn{i});
end
[E2, ~] = e3g_post(E2, x, acc, zv, k_now, Inf, ge, dt, em_old);        % the calibration step
E2.cal_new = false;                                                    % the caller: F.post.cal_new = false, then E3G_CAL_APPLY (em_new here)
k2 = k_now + round((g.T_upd + 1)/dt);
assert(mod(k2 - ge/2 + 1, ge) ~= 0);
[E2, ~] = e3g_post(E2, x, acc, zv, k2, Inf, ge, dt, em_new);
nk = numel(E2.e2_t);
er = max(abs(E2.e2_W(:) - reshape(Wtrue(:, E2.e2_t), [], 1)));
fprintf('test_e3g_remake REM2: %d samples kept, max |sample - planted wind| %.2e (old model %.2e), e2_remake %d\n', nk, er, ...
    max(abs(Wold(:) - Wtrue(:))), E2.e2_remake);
assert(nk > 0);
assert(er <= 1e-6, 'the samples were not re-made with the calibrated drag model');
assert(~E2.e2_remake);

%% REM3: e2_reobs true re-makes at every update, also at the calibration step
g3 = g;
g3.e2_reobs = true;
E3 = e3g_post_init(g3, em_old);
for i = 1:numel(fn)
    E3.(fn{i}) = E0.(fn{i});
end
E3.g = g3;
[E3, ~] = e3g_post(E3, x, acc, zv, k_now, Inf, ge, dt, em_old);
assert(~E3.e2_remake);
