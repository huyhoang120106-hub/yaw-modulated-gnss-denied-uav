% TEST_P3N_MISSION Stage S5, ticket T-M (analysis/staged/env/S5_tickets.md, S5_design.md Sections 1, 5, 11):
% the NM mission in 3D as a state machine on P3N_ADVANCE, one flyer behind P3N_FLYER_MAKE / _STEP / _NAV / _LOG.
%   1  P3N_REF equals the 2D MIS_REF (text taken from experiments/wpn/wpn_simulate.m, run as is) at 200 random times,
%      and the B3 pre-loss path P3_MISSION_REF; p, v, a continuous at every segment switch
%   2  truth mode: 10 s of P3N_ADVANCE equals P3_MISSION mode 'truth' (1 Hz log, <= 1e-9)
%   3  e0 mode, flyer 'e3x0': 10 s equals P3_MISSION mode 'e0' (p_e0, <= 1e-9)
%   4  scripted short mission reaches every phase in order
%   5  fallback (the ret_max branch) with a test edge shift; the stop rules of P3N_CHECK on synthetic states
%   6  mission values equal the 2D cells (nm_cells(1), s3_cells('rn') e2cm, env_run M0)
%   7  static: one flyer behind the four functions, no persistent, no truth names in the flyer files
%   8  seg-mode mechanics: one measured segment (its row only as wind), 15 s
% Seeds: dev block 92801-92850 (S5 unit and mechanics checks only; 92816-92850 are T-M's): 92816-92824 here.
% No flight on GitHub. Values marked TEST ONLY in the cfg structs shorten the mission for the test and are not
% mission values.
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
% Values shared by several sections, built here because every %% section runs alone under runtests (bug L14): the setup of
% section 1 (its asserts stay there) with the ramp times v, Tr, Tv that 4, 5 and 6 read, the wind of 2 and 3, the config of 4 and 5.
cfg1 = struct('c', c, 'T_draw', 30, 'wind', struct('mean', [3; 1; 0], 'sigma_u', 1), ...
    'wind_nom', struct('mean', [3; 1; 0], 'sigma', 1), 'truth_drag', 'mp', 'pre_fig8', true);   % the B3 pre-loss path for the parity
[S1, C1] = p3n_setup(pw, p3, mp, n3, 92816, 'e3x0', [], cfg1);
v = mp.v;
Tr = C1.mis.T_ramp;
Tv = C1.mis.T_rev;
wind = struct('mean', [3; 1; 0], 'sigma_u', 1);
cfg4 = struct('mode', 'flyer', 'c', c, 'T_draw', 140, 'wind', struct('mean', [-2; 1; 0], 'sigma_u', 0.5), 'wind_nom', struct('mean', [-2; 1; 0], 'sigma', 0.5), ...
    't_loss', 14.013, ...                                    % TEST ONLY: loss time
    'cal_sweep', 0, 'pre_fig8', false, 'traj', struct('t_start', 2, 't_stop', 6), ...   % TEST ONLY: straight at 5 m/s from 11 s
    'mis', struct('Tfwd', 5, 'loops', [1 1], 'horizon', 10, 'back', 10, 'cal_tail', 2, 'f8_amp', 2));   % TEST ONLY

%% 1 P3N_REF equals the 2D MIS_REF (text of wpn_simulate.m) and P3_MISSION_REF
src = fileread(fullfile(root, 'experiments', 'wpn', 'wpn_simulate.m'));
hd = 'function ref = mis_ref(t, M, C)';
i0 = strfind(src, hd);
assert(numel(i0) == 1, 'mis_ref not found exactly once in wpn_simulate.m');
rest = src(i0:end);
ie = strfind(rest(2:end), [char(10) 'function ']);   % the function ends where the next one starts
assert(~isempty(ie));
body = strrep(rest(1:ie(1)), hd, 'function ref = p3n_test_mis_ref2d(t, M, C)');
tdir = tempname();
mkdir(tdir);
fid = fopen(fullfile(tdir, 'p3n_test_mis_ref2d.m'), 'w');
fwrite(fid, [body, char(10)]);
fclose(fid);
addpath(tdir);
assert(Tv == 2*Tr && Tr == wpr_params(pw).T_ramp && v == mp.v);
% a mission-like segment table built with the relearn formulas (wpn_simulate.m:1913-1931, 2061-2076, 2128)
t_det = 200;
s0 = 50;
pe = 51;
s_h = pe - (v*Tr/2 + 25);
s_rev = s0 + v*Tv + (-v - v)*Tv/2;
t_dec = t_det + Tv + (s_rev - (s_h + v*Tr/2))/v;
t_h0 = t_dec + Tr;
Tf = 30;
s_f = s_h - v*Tf;
t_d = t_h0 + Tf;
t8 = t_d + Tr;
T8 = 20;
nl = 2;
t_c = t8 + nl*T8;
seg = [t_det, s0, v, -v, Tv; t_dec, s_h + v*Tr/2, -v, 0, Tr; t_h0, s_h, 0, -v, Tr; t_d, s_f + v*Tr/2, -v, 0, Tr; ...
    t_c, s_f, 0, v, Tr];
M3 = struct('t_sw', t_det, 'seg', seg, 'f8', [t8, T8, s_f, 7, nl], 'f8_yaw', [], 'yaw_turn', []);
rs = rand_stream(92817);
tr_all = t_det + (t_c + 40 - t_det)*stream_rand(rs, 1, 200);
emax = 0;
cases = {'plain', 'f8', 'f8yaw', 'turn'};
for ic = 1:4
    Mc = M3;
    switch cases{ic}
        case 'plain'
            Mc.f8 = [];
        case 'f8yaw'
            Mc.f8_yaw = [pi/2, 2];
        case 'turn'
            Mc.f8 = [];
            Mc.yaw_turn = t_det + 3;
    end
    M2 = Mc;
    M2.sweep = [];
    C2 = struct('psi0', C1.psi0, 'mis', struct('T_rev', Tv));
    for it = (ic - 1)*50 + (1:50)
        t = tr_all(it);
        ref = p3n_test_mis_ref2d(t, M2, C2);
        r = p3n_ref(t, Mc, C1);
        e3 = [r.p(1:2) - ref(1:2); r.v(1:2) - ref(3:4); r.a(1:2) - ref(5:6); r.psi - ref(7); r.psi_dot - ref(8)];
        emax = max(emax, max(abs(e3)));
        assert(r.p(3) == -mp.alt && r.v(3) == 0 && r.a(3) == 0);
    end
end
fprintf('test_p3n_mission 1: p3n_ref vs 2D mis_ref, max abs diff %.2e over 200 times\n', emax);
assert(emax <= 1e-12);
% continuity of p, v, a at every segment switch and at the figure-eight start / end
sw = [seg(2:end, 1).', t8, t8 + nl*T8];
for i = 1:numel(sw)
    ra = p3n_ref(sw(i) - 1e-12, M3, C1);
    rb = p3n_ref(sw(i), M3, C1);
    assert(norm(ra.p - rb.p) <= 1e-9 && norm(ra.v - rb.v) <= 1e-9 && norm(ra.a - rb.a) <= 1e-9, ...
        'reference jumps at t = %g', sw(i));
end
% the pre-loss path is P3_MISSION_REF (B3a: WP-R path + take-off heading sweeps), 200 random times
Mp = S1.mis;
assert(isinf(Mp.t_sw) && isempty(Mp.stop));
tp = 250*stream_rand(rs, 1, 200);
ep = 0;
for it = 1:200
    r = p3n_ref(tp(it), Mp, C1);
    rb = p3_mission_ref(tp(it), pw, mp);
    ep = max([ep, max(abs(r.p - rb.p)), max(abs(r.v - rb.v)), max(abs(r.a - rb.a)), abs(r.psi - rb.psi)]);
end
fprintf('test_p3n_mission 1: pre-loss path vs p3_mission_ref, max abs diff %.2e\n', ep);
assert(ep <= 1e-12);
rmpath(tdir);
delete(fullfile(tdir, 'p3n_test_mis_ref2d.m'));
rmdir(tdir);

%% 2 truth mode: P3N_ADVANCE equals P3_MISSION mode 'truth' (10 s, Dryden wind)
seed = 92818;
o = struct('T', 10, 'mode', 'truth', 'wind', wind);
out = p3_mission(pw, p3, mp, seed, o);
cfg = struct('mode', 'truth', 'T_draw', o.T + 10, 'wind', wind, 'truth_drag', 'mp', 'pre_fig8', true);
[S, C] = p3n_setup(pw, p3, mp, n3, seed, [], [], cfg);
S = p3n_advance(S, round(o.T/dt), C);
nl_ = size(out.log.p, 2);
assert(S.ntr == nl_ && S.k == round(o.T/dt));
e = max(max(abs(S.tr.p(:, 1:nl_) - out.log.p)));
fprintf('test_p3n_mission 2: truth mode, max |p - p_B3| = %.2e m over %d log points\n', e, nl_);
assert(e <= 1e-9);
assert(max(max(abs(S.tr.v(:, 1:nl_) - out.log.v))) <= 1e-9);
assert(max(abs(S.tr.tilt(1:nl_) - out.log.tilt)) <= 1e-9);

%% 3 e0 mode: flyer 'e3x0' equals P3_MISSION mode 'e0' (10 s, Dryden wind)
seed = 92819;
o = struct('T', 10, 'mode', 'e0', 'c', c, 'wind', wind, 'wind_nom', struct('mean', [3; 1; 0], 'sigma', 1));
out = p3_mission(pw, p3, mp, seed, o);
cfg = struct('mode', 'flyer', 'c', c, 'T_draw', o.T + 10, 'wind', wind, 'wind_nom', o.wind_nom, 'truth_drag', 'mp', 'pre_fig8', true);
[S, C] = p3n_setup(pw, p3, mp, n3, seed, 'e3x0', [], cfg);
t0 = tic;
S = p3n_advance(S, round(o.T/dt), C);
wall10 = toc(t0);
nl_ = size(out.log.p_e0, 2);
e0 = max(max(abs(S.tr.pf(:, 1:nl_) - out.log.p_e0)));
ev0 = max(max(abs(S.tr.vf(:, 1:nl_) - out.log.v_e0)));
et = max(max(abs(S.tr.p(:, 1:nl_) - out.log.p)));
fprintf('test_p3n_mission 3: e0 mode, max |p_e0 - B3| = %.2e m, |v_e0| %.2e, |p truth| %.2e (wall %.1f s for 10 s)\n', ...
    e0, ev0, et, wall10);
assert(e0 <= 1e-9 && ev0 <= 1e-9 && et <= 1e-9);
assert(abs(S.nsat/S.k - out.frac_sat) <= 1e-12 && abs(S.ncl/S.k - out.frac_clamp) <= 1e-12);

%% 4 scripted short mission: detection, return, regain, back leg, loop, calibration window, run-up, entry, final pass
seed = 92820;
C0 = struct('p', pw, 'p3', p3, 'mp', mp, 'n3', n3, 'seg', [], 'cfg', cfg4);
t0 = tic;
R = p3n_mission(C0, seed, 'e3x0');
wall4 = toc(t0);
ev = R.events;
k_loss = round(cfg4.t_loss/dt);
assert(abs(ev.t_loss - k_loss*dt) < dt/2);
assert(abs(ev.t_det - ceil(k_loss/ge)*ge*dt) < dt/2 && ev.t_det > ev.t_loss);
tt = [ev.t_loss, ev.t_det, ev.t_regain, ev.t_back, ev.t_f8, ev.t_runup, ev.t_entry];
fprintf('test_p3n_mission 4: events loss %.3f det %.3f regain %.3f back %.3f f8 %.3f runup %.3f entry %.3f cal_end %.3f end %.3f (wall %.1f s)\n', ...
    tt(1:6), tt(7), ev.t_cal_end, R.S.k*dt, wall4);
assert(all(diff(tt) > 0), 'events not strictly increasing');
assert(ev.t_cal_end > ev.t_runup && ev.n_loops == 1);
assert(R.regained && R.entered && ~R.fallback && ~ev.fallback);
% the legs follow the 2D formulas (relearn_mission, relearn_leg 'nm') from the logged geometry
g = R.geom;
Tr = R.C.mis.T_ramp;
Tv = R.C.mis.T_rev;
v = mp.v;
mm = R.C.M;
s_h = g.s_eh - (v*Tr/2 + mm.back);
assert(abs(g.s_h - s_h) < 1e-9);
s_rev = g.r0(1) + g.r0(2)*Tv + (-v - g.r0(2))*Tv/2;
t_dec = ev.t_det + Tv + (s_rev - (s_h + v*Tr/2))/v;
assert(abs(ev.t_back - round((t_dec + Tr)/dt)*dt) < dt/2);
assert(abs(g.s_f - (s_h - v*mm.Tfwd)) < 1e-9);
assert(abs(ev.t_f8 - (ev.t_back + mm.Tfwd + Tr)) < dt);
assert(abs(ev.t_runup - (ev.t_f8 + ev.n_loops*R.C.mis.T8)) < dt);
assert(abs(ev.t_cal_end - (ev.t_runup + Tr + mm.cal_tail)) < dt);
% regained when the TRUE position is back over the edge; entered when it crosses it again
assert(abs(g.x_regain - g.s_e) < v*dt*2 && g.x_regain < g.s_e);
assert(abs(g.x_entry - g.s_e) < v*dt*2 && g.x_entry >= g.s_e);
% the vehicle really reached the stop point and the figure-eight, and flew the final pass to the horizon
St = R.S;
assert(abs(St.k*dt - (ev.t_entry + mm.horizon)) < dt);
ib = find(abs(St.tr.t(1:St.ntr) - round(ev.t_back)) < 1e-9, 1);
assert(abs(St.tr.p(1, ib) - g.s_h) < 5 && abs(St.tr.v(1, ib)) < 2, 'not at the stop point at t_back');
assert(St.tr.p(1, St.ntr) - g.s_e > 0.8*v*(mm.horizon - 1));
assert(ev.pass_cut == 0, 'a final pass inside the draws is not cut');
% L18: draws that end 5 s before the horizon cut the pass there, log the cut, and the flight still ends cleanly
cfg4c = cfg4;
cfg4c.T_draw = ev.t_entry + mm.horizon - 5;         % TEST ONLY
Rc = p3n_mission(struct('p', pw, 'p3', p3, 'mp', mp, 'n3', n3, 'seg', [], 'cfg', cfg4c), seed, 'e3x0');
assert(Rc.entered, 'the shorter draws change the wind, the flight still enters');
cut = Rc.events.t_entry + mm.horizon - cfg4c.T_draw;   % the draws are drawn over T_draw, so the entry may move a little
assert(cut > 0 && abs(Rc.events.pass_cut - cut) < 2*dt, 'the cut is logged');
assert(Rc.S.k == Rc.C.nk_draw, 'the pass ends at the last draw');
fprintf('test_p3n_mission 4c: draws end before the horizon: pass cut %.2f s at step %d of %d\n', Rc.events.pass_cut, Rc.S.k, Rc.C.nk_draw);
assert(Rc.events.reenter_cut == 0, 'a re-entry inside the draws is not cut');
% L23: draws that end 5 s into the run-up cut the re-entry window there, log the cut, and the flight ends as a non-entry
cfg4d = cfg4;
cfg4d.T_draw = ceil(ev.t_runup) + 5;               % TEST ONLY; whole seconds, so the GNSS and magnetometer draws (floor(T rate)) cover every sample
Rd = p3n_mission(struct('p', pw, 'p3', p3, 'mp', mp, 'n3', n3, 'seg', [], 'cfg', cfg4d), seed, 'e3x0');
assert(Rd.regained && ~Rd.entered, 'the cut run-up cannot reach the zone');
assert(Rd.events.reenter_cut > 0 && isnan(Rd.events.t_entry), 'the re-entry cut is logged');
assert(Rd.S.k == Rd.C.nk_draw, 'the re-entry ends at the last draw');
fprintf('test_p3n_mission 4d: draws end in the run-up: re-entry cut %.2f s at step %d of %d\n', Rd.events.reenter_cut, Rd.S.k, Rd.C.nk_draw);
% L39: draws that end in the back leg, or in the figure-eight, end the flight there as a non-entry (never an error)
Td = [floor(ev.t_f8) - 3, ceil(ev.t_f8) + 3];      % TEST ONLY
for i = 1:2
    cfg4d.T_draw = Td(i);
    Re = p3n_mission(struct('p', pw, 'p3', p3, 'mp', mp, 'n3', n3, 'seg', [], 'cfg', cfg4d), seed, 'e3x0');
    assert(Re.regained && ~Re.entered && isnan(Re.events.t_entry) && Re.S.k == Re.C.nk_draw, 'cut at the last draw, not entered');
    assert(Re.events.reenter_cut > Rd.events.reenter_cut, 'the missing time is logged');
    fprintf('test_p3n_mission 4e: draws end at %.0f s (figure-eight from %.1f s): cut %.2f s\n', Td(i), ev.t_f8, Re.events.reenter_cut);
end
pft = St.tr.pf(:, 1:St.ntr); assert(all(isfinite(pft(:))));
lg = p3n_flyer_log(St.F);
assert(isequal(size(lg.Pp), [3 3]) && numel(lg.p) == 3);
assert(all(isfinite(lg.Pp(:))) && lg.Pp(1, 1) > 0);
nm = norm(St.tr.p(1:2, St.ntr) - St.tr.pf(1:2, St.ntr));
fprintf('test_p3n_mission 4: horizontal error at the end of the final pass %.2f m, sigma_N %.2f m\n', nm, sqrt(lg.Pp(1, 1)));

%% 5 fallback (ret_max branch, test edge shift) and the stop rules of P3N_CHECK
cfg5 = cfg4;
cfg5.mis.test_edge_shift = 15;                      % TEST ONLY: the true edge moved back by 15 m (the unaided vehicle is about 20 m off its estimate there)
cfg5.mis.ret_max = 30;                              % TEST ONLY
cfg5.stop_after = 'return';                         % TEST ONLY: stop the mission after the return block
cfg5.T_draw = 80;
C0 = struct('p', pw, 'p3', p3, 'mp', mp, 'n3', n3, 'seg', [], 'cfg', cfg5);
t0 = tic;
R5 = p3n_mission(C0, 92821, 'e3x0');
wall5 = toc(t0);
e5 = R5.events;
fprintf('test_p3n_mission 5: fallback %d regained %d t_back %.2f t_regain %.2f t_anchor %.2f s_h %.2f s_hy %.2f (wall %.1f s)\n', ...
    R5.fallback, R5.regained, e5.t_back, e5.t_regain, e5.t_anchor, R5.geom.s_h, R5.geom.s_hy, wall5);
assert(R5.fallback && e5.fallback && R5.regained);
assert(e5.t_regain > e5.t_back && e5.t_regain <= e5.t_back + cfg5.mis.ret_max);
assert(abs(e5.t_anchor - (e5.t_regain + n3.mis.ret_settle)) < dt);
assert(abs(R5.geom.x_regain - R5.geom.s_e) < v*dt*2);
% re-anchored on the flyer's own estimate: the new stop point and learned edge (wpn_simulate.m:1962-1970)
assert(abs(R5.geom.s_hy - (R5.geom.xa(1) + R5.geom.xa(2)*Tr/2)) < 1e-9);
assert(abs(R5.geom.s_eh - (R5.geom.xa(1) + v*(e5.t_anchor - e5.t_regain))) < 1e-9);
% never regained within ret_max: the mission ends there, no figure-eight
cfg5b = cfg5;
cfg5b.mis.test_edge_shift = 4000;
cfg5b.mis.ret_max = 5;
C0 = struct('p', pw, 'p3', p3, 'mp', mp, 'n3', n3, 'seg', [], 'cfg', cfg5b);
R5b = p3n_mission(C0, 92821, 'e3x0');
assert(R5b.fallback && ~R5b.regained && ~R5b.entered && isnan(R5b.events.t_regain) && isnan(R5b.events.t_f8));
% stop rules on synthetic states (wpn_simulate.m:2335-2399)
Cx = struct('dt', dt);
Sx = struct('x', zeros(17, 1), 'mis', struct('s_e', 100, 'stop', 'reenter', 'out_seen', false, 'result', '', ...
    'turned', true, 'k_hor', 1000));
Sx.x(1) = 105;                                      % inside the zone, never seen outside: not entered
[Sx, done] = p3n_check(Sx, Cx, 10);
assert(~done && ~Sx.mis.out_seen && isempty(Sx.mis.result));
Sx.x(1) = 90;                                       % outside: seen
[Sx, done] = p3n_check(Sx, Cx, 11);
assert(~done && Sx.mis.out_seen);
Sx.x(1) = 100;                                      % back on the edge (>=): entered
[Sx, done] = p3n_check(Sx, Cx, 12);
assert(done && strcmp(Sx.mis.result, 'entered'));
Sy = Sx;
Sy.mis = struct('s_e', 100, 'stop', 'trial', 'out_seen', false, 'result', '', 'turned', true, 'k_hor', 50);
Sy.x(1) = 100;                                      % at the edge: still inside
[Sy, done] = p3n_check(Sy, Cx, 20);
assert(~done && isempty(Sy.mis.result));
Sy.x(1) = 99.9;                                     % under the edge: regained
[Sy, done] = p3n_check(Sy, Cx, 21);
assert(done && strcmp(Sy.mis.result, 'regained'));
Sy.mis.result = '';
Sy.x(1) = 120;
[Sy, done] = p3n_check(Sy, Cx, 50);                 % horizon without regain: censored
assert(done && strcmp(Sy.mis.result, 'censored'));
Sy.mis.result = '';
Sy.x(1) = 99;
[Sy, done] = p3n_check(Sy, Cx, 50);                 % regained wins over the horizon at the same step
assert(done && strcmp(Sy.mis.result, 'regained'));
Sz = Sy;
Sz.mis.stop = '';
Sz.mis.result = '';
[Sz, done] = p3n_check(Sz, Cx, 9999);               % no stop rule: nothing happens
assert(~done && isempty(Sz.mis.result));

%% 6 mission values equal the 2D cells
[conds, ~] = nm_cells(1);
rl = conds(1).relearn;
M = n3.mis;
assert(M.back == rl.back && M.Tfwd == rl.Tfwd && M.cal_tail == rl.cal_tail && M.ret_max == rl.ret_max && ...
    M.ret_settle == rl.ret_settle && M.tol == rl.tol && M.until_regain == rl.until_regain);
assert(conds(1).T_extra == M.T_extra);
[cc, ~] = s3_cells('rn');
ie2 = find(strcmp({cc.main}, 'e2cm'));
assert(~isempty(ie2));
r2 = cc(ie2(1)).relearn;
assert(isequal(M.loops, r2.loops) && M.ours.f8_amp == r2.f8_amp && M.ours.f8_yaw == r2.f8_yaw && ...
    M.ours.cal_all == r2.cal_all);
for im = {'e0p', 'iaer', 'vbt'}
    i3 = find(strcmp({cc.main}, im{1}));
    r3 = cc(i3(1)).relearn;
    assert(isequal(M.loops, r3.loops) && ~isfield(r3, 'f8_amp') && ~isfield(r3, 'f8_yaw') && ~isfield(r3, 'cal_all'));
end
srcE = fileread(fullfile(root, 'experiments', 'p2', 'env_run.m'));
tk = regexp(srcE, '''horizon'', (\d+),', 'tokens', 'once');
assert(str2double(tk{1}) == M.horizon, 'horizon %s in env_run.m vs %g', tk{1}, M.horizon);
tk = regexp(srcE, '''reenter_max'', (\d+),', 'tokens', 'once');
assert(str2double(tk{1}) == M.reenter_max);
assert(M.rev_factor == 2 && Tv == M.rev_factor*Tr);
[bad, nval] = p3_param_classes(fullfile(root, 'config', 'p3n_params.m'));
assert(isempty(bad), 'untagged: %s', strjoin(bad, '; '));
[bad, nval2] = p3_param_classes(fullfile(root, 'config', 'p3n_flyers.m'));
assert(isempty(bad), 'untagged: %s', strjoin(bad, '; '));
fprintf('test_p3n_mission 6: mission values equal the 2D cells; %d + %d tagged values\n', nval, nval2);

%% 6b early stop at e_stop (2D: the flight ends once the flyer is beyond it) and the default pre-loss path
[~, ~, e_stop2d] = s3_cells('rn');
assert(n3.mis.e_stop == e_stop2d && n3.mis.pre_fig8 == false);
cfgE = struct('mode', 'flyer', 'c', c, 'T_draw', 20, 'wind', struct('mean', [3; 1; 0], 'sigma_u', 1), 'mis', struct('e_stop', 0.01));   % TEST ONLY
[SE, CE] = p3n_setup(pw, p3, mp, n3, 92823, 'e3x0', [], cfgE);
SE = p3n_advance(SE, round(10/dt), CE);
assert(SE.out && SE.k < round(10/dt) && SE.ntr >= 1);
SE = p3n_advance(SE, round(10/dt), CE);             % returns at once once out
assert(SE.out && SE.k < round(10/dt));

%% 7 static: one flyer behind four functions, no persistent, no truth names in the flyer files
fm = {'experiments/p3d/p3n_mission.m', 'experiments/p3d/p3n_advance.m', 'experiments/p3d/p3n_check.m', ...
    'experiments/p3d/p3n_ref.m', 'experiments/p3d/p3n_setup.m', 'experiments/p3d/p3n_run.m'};
ff = {'estimator/p3n_flyer_make.m', 'estimator/p3n_flyer_step.m', 'estimator/p3n_flyer_nav.m', ...
    'estimator/p3n_flyer_log.m', 'config/p3n_flyers.m'};
nbad = 0;
for i = 1:numel(fm) + numel(ff)
    if i <= numel(fm)
        f = fm{i};
    else
        f = ff{i - numel(fm)};
    end
    lines = regexp(fileread(fullfile(root, f)), '\r?\n', 'split');
    for j = 1:numel(lines)
        code = lines{j};
        k = strfind(code, '%');
        if ~isempty(k)
            code = code(1:k(1) - 1);
        end
        hit = [];
        if ~isempty(regexp(code, '\<persistent\>', 'once'))
            hit = 'persistent';
        elseif ~isempty(regexp(code, '\<global\>', 'once'))
            hit = 'global';
        elseif i <= numel(fm) && ~isempty(regexp(code, '\<F\.(x|P|em|om|info|k|kind)\>', 'once'))
            hit = 'flyer state read outside nav / log';
        elseif i > numel(fm) && ~isempty(regexp(code, '\<(xt|x_true|truth|truth_drag|wind_true)\>', 'once'))
            hit = 'truth name in a flyer file';
        end
        if ~isempty(hit)
            nbad = nbad + 1;
            fprintf('test_p3n_mission 7: %s line %d: %s: %s\n', f, j, hit, strtrim(lines{j}));
        end
    end
end
assert(nbad == 0);

%% 8 seg-mode mechanics: a measured segment (dev wind data, any seed), 15 s, no mission event
seed = 92822;
tab = p3n_seg_table(fullfile(root, 'data', 's3_segments.csv'));
Bk = load(fullfile(root, 'data', 's3_wind.mat'));
ia = find(strcmp({tab.source}, 'asit'), 1);
im_ = find(strcmp({tab.source}, 'motus'), 1);
for sr = tab([ia, im_])
    cfg8 = struct('mode', 'flyer', 'c', c, 'T_draw', 40);
    [S, C] = p3n_setup(pw, p3, mp, n3, seed, 'e3x0', struct('Bk', Bk, 'sr', sr), cfg8);
    assert(strcmp(C.W.vert, 'measured') == strcmp(sr.source, 'asit'));
    S = p3n_advance(S, round(15/dt), C);
    pfs = S.tr.pf(:, 1:S.ntr); assert(all(isfinite(pfs(:))) && S.k == round(15/dt));
    % the truth wind in the log is the segment at the log time (horizontal), 1:1 in time
    jl = S.ntr - 1;
    w15 = p3n_wind_at(C.W, S.tr.t(jl));
    assert(norm(S.tr.wind(1:2, jl) - w15(1:2)) <= 1e-12);
    if strcmp(C.W.vert, 'measured')
        assert(norm(S.tr.wind(3, jl) - w15(3)) <= 1e-12);
    end
    fprintf('test_p3n_mission 8: %s segment, 15 s, horizontal error %.2f m\n', sr.source, ...
        norm(S.tr.p(1:2, S.ntr) - S.tr.pf(1:2, S.ntr)));
end
disp('test_p3n_mission: pass');
