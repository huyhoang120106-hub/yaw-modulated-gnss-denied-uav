% TEST_E3G_FLYER Stage S5, ticket T-Q: the flyers 'e2cm' and 'e0cm' (E3X core + E3G_PRE + E3G_POST + E3G_CAL_APPLY) in the 3D mission.
%   1  configurations: e2cm / e0cm differ only in e2_apply; both on path 'ours' with kd_meas 'inflate'; e3x0 has no post block
%   2  the scripted short mission of test_p3n_mission with 'e2cm': the calibration window opens at the first loop's start and
%      closes cal_tail s after the speed-up (P3N_FLYER_CAL), the blocks of the window are kept, the fit runs once at its end,
%      the flyer's own outage start F.kl is set by its missed fixes (not by the true loss time) and cleared at the regain
%   3  E3G_PRE is on: the accelerometer variance of the flyer is its fixed tuning plus the measured excess (em.R_acc >= R_acc0)
%   4  a flyer without a post block (e3x0) is unchanged by P3N_FLYER_CAL
%   5  the T-L log at the loss (env.dn0, ram0, gust0) agrees with the flyer's own readings at that step
% Seeds: dev block 92801-92850 (S5 unit and mechanics checks only): 92840 here. No flight on GitHub. Values marked TEST ONLY
% shorten the mission for the test and are not mission values.
root = add_project_paths();
for d = {'wpr', 'wpn', 'p3d', 'p2'}
    addpath(fullfile(root, 'experiments', d{1}));
end
p = params_default();
c = sk8_px4_params(p);
pw = wpn_sk8px4(p, wpr_params(p), c, 'WORST');
p3 = p3_sk8px4(p3_params(pw), c);
mp = p3_mission_params(pw, p3);
n3 = p3n_params(pw, p3);
dt = 1/pw.imu.rate;
ge = round(pw.imu.rate/p3.gnss.rate);
% The flight setup shared by sections 2 to 5 (every %% section runs alone under runtests, bug L14)
seed = 92840;
wind = struct('mean', [-2; 1; 0], 'sigma_u', 0.5);
cfg = struct('mode', 'flyer', 'c', c, 'T_draw', 140, 'wind', wind, 'wind_nom', struct('mean', [-2; 1; 0], 'sigma', 0.5), ...
    't_loss', 14.013, 'cal_sweep', 0, 'pre_fig8', false, 'traj', struct('t_start', 2, 't_stop', 6), ...   % TEST ONLY: as test_p3n_mission 4
    'mis', struct('Tfwd', 5, 'loops', [1 1], 'horizon', 10, 'back', 10, 'cal_tail', 2, 'f8_amp', 2));     % TEST ONLY

%% 1 configurations
a = p3n_flyers('e2cm', pw, p3);
b = p3n_flyers('e0cm', pw, p3);
z = p3n_flyers('e3x0', pw, p3);
assert(strcmp(a.kind, 'e3x') && strcmp(a.path, 'ours') && strcmp(a.em.kd_meas, 'inflate') && a.post.e2_apply && a.post.e2 && a.post.e2_obs);
assert(strcmp(b.path, 'ours') && strcmp(b.em.kd_meas, 'inflate') && ~b.post.e2_apply);
assert(strcmp(a.post.cal_method, 'sm') && ~a.post.cal_pre && a.post.cal && strcmp(a.post.cal_wind, 'filter'));
b2 = b.post;
b2.e2_apply = true;
assert(isequal(b2, a.post));
assert(~isfield(z, 'post'));

%% 2 + 3 the scripted short mission with e2cm
C0 = struct('p', pw, 'p3', p3, 'mp', mp, 'n3', n3, 'seg', [], 'cfg', cfg);
R = p3n_mission(C0, seed, 'e2cm');
ev = R.events;
F = R.S.F;
assert(R.regained && R.entered && ~isempty(F.post));
po = F.post;
fprintf('test_e3g_flyer 2: window [%.3f %.3f], events f8 %.3f cal_end %.3f; %d calibration blocks, cal.ok %d n %d; kl %d (t %.3f)\n', ...
    po.g.cal_post, ev.t_f8, ev.t_cal_end, size(po.Uc, 2), po.cal.ok, po.cal.n, F.kl, F.kl*dt);
assert(abs(po.g.cal_post(1) - ev.t_f8) < dt && abs(po.g.cal_post(2) - ev.t_cal_end) < dt);
assert(po.cal_pd && ~po.cal_new && ~isempty(po.cal) && po.cal.n >= size(po.Uc, 2) - 1 && po.cal.n <= size(po.Uc, 2) && po.cal.n >= 10);   % the last block of the window lands ge/2 steps after the fit, as in 2D;
assert(all(po.Tc >= po.g.cal_post(1)) && all(po.Tc < po.g.cal_post(2)) && all(diff(po.Tc) > 0));
assert(isfinite(F.kl) && F.kl*dt > ev.t_entry && mod(F.kl, ge) == 0);     % the final pass leaves the zone: a missed fix
assert(F.kl*dt < ev.t_entry + 20);
em = F.em;
assert(all(em.R_acc >= em.R_acc0 - 1e-15) && all(isfinite(em.R_acc)));
assert(isequal(em.D2, em.dm.D2));
lg = p3n_flyer_log(F);
assert(isequaln(lg.cal, po.cal) && isequaln(lg.dn, po.dn) && all(isfinite(lg.dn)));

%% 4 a flyer without a post block is unchanged by P3N_FLYER_CAL
cfg0 = cfg;
cfg0.T_draw = 20;
[S0, ~] = p3n_setup(pw, p3, mp, n3, seed, 'e3x0', [], cfg0);
assert(isempty(S0.F.post));
F1 = p3n_flyer_cal(S0.F, 'open', 12);
F1 = p3n_flyer_cal(F1, 'close', 20);
assert(isequaln(F1, S0.F));
%% 5 the T-L log at the loss (env.dn0, ram0, gust0) agrees with the flyer's own readings at that step
cfg5 = cfg;
cfg5.T_draw = 30;
[S5, C5] = p3n_setup(pw, p3, mp, n3, seed, 'e2cm', [], cfg5);
S5 = p3n_advance(S5, C5.k_loss, C5);
assert(S5.k == C5.k_loss);
lg5 = p3n_flyer_log(S5.F);
assert(all(isfinite(lg5.dn)) && all(lg5.dn > 0));
assert(isequal(S5.L.env.dn0, lg5.dn(:)) && isequal(S5.L.env.ram0, lg5.Racc(:)));
a5 = exp(-C5.dt/lg5.gust.tau(1));
assert(abs(S5.L.env.gust0(1) - lg5.gust.sig(1)*sqrt(1 - a5^2)) < 1e-15 && S5.L.env.gust0(2) == lg5.gust.tau(1));
fprintf('test_e3g_flyer 5: dn0 [%.4g %.4g] ram0 [%.4g %.4g] at the loss, equal to the flyer log\n', S5.L.env.dn0, S5.L.env.ram0);
disp('test_e3g_flyer: pass');
