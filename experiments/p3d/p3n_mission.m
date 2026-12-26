function R = p3n_mission(C0, seed, fname)
%P3N_MISSION The NM mission in 3D as a sequential state machine on P3N_ADVANCE (S5_design.md Section 5; ticket T-M).
%   R = P3N_MISSION(C0, seed, fname): C0 has p, p3, mp, n3, seg ([] or struct Bk, sr) and cfg (see P3N_SETUP); one flyer,
%   one path, no branch copy. Sequence (2D sources: RELEARN_MISSION wpn_simulate.m:1895-2000, RELEARN_LEG 'nm' :2061-2141):
%   1 normal mission, GNSS lost at t_loss; 2 detection at the first missed fix k_det; 3 speed reversal over T_rev and a
%   stop M.back before the edge the flyer learned (its own x(1) at the detection), regained when the TRUE position is
%   back under s_e; 4 fallback (no fix at the stop point): on back at v until the fixes return, at most ret_max, the
%   reference re-anchored ret_settle s after the regain on the flyer's own estimate; 5 back leg Tfwd, then the figure-eight
%   loops (M.loops), the calibration window = all loops or the last one + speed-up + cal_tail (the flyer's own window
%   is the E2 post block, opened and closed by P3N_FLYER_CAL); 6 speed-up from rest into the zone, entry (true x(1) back on s_e), then the final
%   pass straight North at v for M.horizon s, no stop (C1 is judged offline, RN revision 12; no flown turn-back, Q10).
%   R: events (t_loss, t_det, t_regain, t_back (stop point), t_leg (back leg start), t_f8, t_runup, t_cal_end,
%   t_entry, t_anchor, fallback, n_loops; NaN when not reached), geom (s_e, s_eh, s_h, s_hy, s_f, r0 = [s, v] at the
%   detection, x_regain, x_entry, xa), regained, entered, fallback, S (final state with the 1 Hz trace S.tr), C.
%   Flyers '<base>_v..' (stage SPEED): the final pass at another speed (PASS_SPEED below), R.speed = its log; every other flyer is unchanged.
%   cfg.stop_after 'return' ends the mission after the return block (TEST ONLY).
[S, C] = p3n_setup(C0.p, C0.p3, C0.mp, C0.n3, seed, fname, C0.seg, C0.cfg);
assert(strcmp(C.mode, 'flyer'), 'p3n_mission:mode', 'the mission flies a flyer');
M = C.M;
dt = C.dt;
v = C.mis.v;
Tr = C.mis.T_ramp;
Tv = C.mis.T_rev;
T8 = C.mis.T8;
nan = NaN;
ev = struct('t_loss', C.k_loss*dt, 't_det', C.k_det*dt, 't_regain', nan, 't_back', nan, 't_leg', nan, 't_f8', nan, ...
    't_runup', nan, 't_cal_end', nan, 't_entry', nan, 't_anchor', nan, 'fallback', false, 'n_loops', 0, 'pass_cut', nan, ...
    'reenter_cut', nan);
geom = struct('s_e', nan, 's_eh', nan, 's_h', nan, 's_hy', nan, 's_f', nan, 'r0', [nan nan], 'x_regain', nan, ...
    'x_entry', nan, 'xa', [nan nan]);
R = struct('events', ev, 'geom', geom, 'regained', false, 'entered', false, 'fallback', false, 'S', [], 'C', C);
% 1-2 normal mission to the detection
S = p3n_advance(S, C.k_det, C);
t_det = C.k_det*dt;
r0 = p3n_ref(t_det, S.mis, C);
nav = p3n_flyer_nav(S.F);
s_eh = nav.p(1);                            % the edge the flyer learned: its own estimate at the detection
geom.r0 = [r0.p(1), r0.v(1)];
geom.s_e = S.mis.s_e;
% 3 return: reversal, stop M.back before the learned edge
s_h = s_eh - (v*Tr/2 + M.back);
s_rev = r0.p(1) + r0.v(1)*Tv + (-v - r0.v(1))*Tv/2;
t_dec = t_det + Tv + (s_rev - (s_h + v*Tr/2))/v;
t_h0 = t_dec + Tr;
k_h0 = round(t_h0/dt);
S.mis.t_sw = t_det;
S.mis.seg = [t_det, r0.p(1), r0.v(1), -v, Tv; t_dec, s_h + v*Tr/2, -v, 0, Tr];
S.mis.turned = true;
S.mis.stop = 'trial';
S.mis.result = '';
S.mis.k_hor = k_h0;
if ~isempty(M.test_edge_shift)
    S.mis.s_e = S.mis.s_e - M.test_edge_shift;      % TEST ONLY: the true edge moved back
    S.Ss.s_e = S.Ss.s_e - M.test_edge_shift;
    geom.s_e = S.mis.s_e;
end
S = p3n_advance(S, min(k_h0, C.nk_draw), C);        % L39: no phase goes past the last wind draw; the later calls then fly nothing and the flight is a non-entry
regained = strcmp(S.mis.result, 'regained');
t_regain = nan;
if regained
    t_regain = S.k*dt;
    geom.x_regain = S.x(1);
end
s_hy = s_h;
t_hy = t_h0;
k_hy = k_h0;
fallback = false;
t_anchor = nan;
% 4 fallback: no fix at the stop point
if ~regained && M.until_regain
    fallback = true;
    S.mis.seg(end + 1, :) = [t_h0, s_h, 0, -v, Tr];
    S.mis.k_hor = k_h0 + round(M.ret_max/dt);
    S.mis.result = '';
    S = p3n_advance(S, min(S.mis.k_hor, C.nk_draw), C);
    if strcmp(S.mis.result, 'regained')
        t_regain = S.k*dt;
        geom.x_regain = S.x(1);
        S.mis.stop = '';
        S.mis.result = '';
        ka = S.k + round(M.ret_settle/dt);
        S = p3n_advance(S, min(ka, C.nk_draw), C);
        nav = p3n_flyer_nav(S.F);
        xa = [nav.p(1), nav.v(1)];
        t_anchor = ka*dt;
        S.mis.seg(end + 1, :) = [t_anchor, xa(1), xa(2), 0, Tr];
        s_hy = xa(1) + xa(2)*Tr/2;
        s_eh = xa(1) + v*(t_anchor - t_regain);
        t_hy = t_anchor + Tr;
        k_hy = round(t_hy/dt);
        regained = true;
        geom.xa = xa;
    end
end
ev.t_regain = t_regain;
ev.t_back = t_h0;
ev.t_leg = t_hy;
ev.t_anchor = t_anchor;
ev.fallback = fallback;
geom.s_eh = s_eh;
geom.s_h = s_h;
geom.s_hy = s_hy;
R.regained = regained;
R.fallback = fallback;
if regained && ~strcmp(C.stop_after, 'return')
    S.mis.stop = '';
    S.mis.result = '';
    S = p3n_advance(S, min(k_hy, C.nk_draw), C);                % to the stop point, in the GNSS zone
    % 5 back leg, figure-eight loops, calibration window
    Tf = M.Tfwd;
    s_f = s_hy - v*Tf;
    t_d = t_hy + Tf;
    S.mis.seg(end + 1, :) = [t_hy, s_hy, 0, -v, Tr];
    S.mis.seg(end + 1, :) = [t_d, s_f + v*Tr/2, -v, 0, Tr];
    t8 = t_d + Tr;
    k8 = round(t8/dt);
    S = p3n_advance(S, min(k8, C.nk_draw), C);
    S.mis.f8 = [t8, T8, s_f, C.f8.amp, Inf];
    S.mis.f8_yaw = C.f8.yaw;
    wl = zeros(2, 0);
    nl = 0;
    while true
        nl = nl + 1;
        if ~(C.f8.cal_all && nl > 1)
            % the flyer's calibration window opens at this loop's start (the last loop unless the settling rule asks for another)
            S.F = p3n_flyer_cal(S.F, 'open', t8 + (nl - 1)*T8);
        end
        kk = k8 + round(nl*T8/dt);
        S = p3n_advance(S, min(kk, C.nk_draw), C);
        nav = p3n_flyer_nav(S.F);
        wl(:, end + 1) = nav.wind(1:2);
        settled = nl >= M.loops(1) && size(wl, 2) >= 2 && norm(wl(:, end) - wl(:, end - 1)) < M.tol;
        if nl >= M.loops(2) || settled
            break;
        end
    end
    t_c = t8 + nl*T8;
    S.mis.f8(5) = nl;
    S.F = p3n_flyer_cal(S.F, 'close', t_c + Tr + M.cal_tail);      % the calibration window ends cal_tail s after the speed-up
    % 6 speed-up from rest, forward through the stop point into the zone
    S.mis.seg(end + 1, :) = [t_c, s_f, 0, v, Tr];
    k_max = kk + round((Tr + (s_eh - s_f + v*Tr/2)/v + M.reenter_max)/dt);
    % L23: as L18 for the final pass, a re-entry window that would outlast the measured wind draws is cut at the last
    % draw; a flyer not back in the zone by then is a non-entry (regained_not_entered), never a crash, and the cut is logged
    % (reenter_cut, s; 0 when the flyer entered first). L39: the same cut in the return, back-leg and figure-eight phases;
    % reenter_cut then counts from the last draw to the end of the re-entry window.
    ev.reenter_cut = max(k_max - C.nk_draw, 0)*dt;
    k_max = min(k_max, C.nk_draw);
    S.mis.stop = 'reenter';
    S.mis.out_seen = false;
    if ~isempty(C.pass)
        [S, R.speed] = pass_speed(S, C, struct('t_v', t_c + Tr + M.cal_tail + C.pass.delay, 't_c', t_c, 's_f', s_f, 'k_max', k_max));
    end
    if ~strcmp(S.mis.result, 'entered')         % always so, except when the edge came before the stage SPEED decision
        S = p3n_advance(S, k_max, C);
    end
    entered = strcmp(S.mis.result, 'entered');
    if entered
        ev.reenter_cut = 0;                     % the flyer entered before the last draw: the cut did not act
    end
    S.mis.stop = '';
    S.mis.result = '';
    ev.t_f8 = t8;
    ev.n_loops = nl;
    ev.t_runup = t_c;
    ev.t_cal_end = t_c + Tr + M.cal_tail;
    geom.s_f = s_f;
    R.entered = entered;
    if entered
        ev.t_entry = S.k*dt;
        S.k_entry = S.k;                        % stage C0: the oracle flyers read the truth from here (P3N_ORC)
        geom.x_entry = S.x(1);
        k_pass = S.k + C.mis.k_hor;
        if ~isempty(C.pass)
            k_pass = S.k + round(C.pass.horizon/dt);
        end
        % L18: the measured wind segments are 1600 s long (data/s3_wind.mat), so the draws cannot be lengthened; a final
        % pass that would outlast them is cut at the last draw and the cut is logged. A flyer still inside a corridor at
        % the cut is a censored row (cen = 1 in the export), never a silent value.
        ev.pass_cut = max(k_pass - C.nk_draw, 0)*dt;
        k_pass = min(k_pass, C.nk_draw);
        S = p3n_advance(S, k_pass, C);          % the final pass: straight North at v, logged to the end
    end
end
R.out = S.out;
R.events = ev;
R.geom = geom;
if ~isempty(C.pass) && isfield(R, 'speed') && isfield(S.mis, 'lag')
    R.speed.lag = S.mis.lag;                    % [s] how long the reference waited for the drone
end
R.S = S;
end

function [S, sp] = pass_speed(S, C, q)
%PASS_SPEED Stage SPEED (SPEED_criteria.md Section 3): inside the GNSS zone, C.pass.delay s after the calibration window's end, the flyer plans its speed
%   (P3N_SPEED_PLAN, logged in every flight of the stage) and the reference changes from the mission speed to the pass speed with the mean acceleration of
%   the mission's own speed-up (v / T_ramp). Until then the flight is the same at every pass speed. The deadline of the entry stays the mission's.
dt = C.dt;
v = C.mis.v;
Tr = C.mis.T_ramp;
k_v = min(round(q.t_v/dt), q.k_max);
S = p3n_advance(S, min(k_v, C.nk_draw), C);
sp = struct('t_speed', NaN, 'v_pass', v, 'auto', C.pass.auto, 'plan', [], 'lag', 0);
if S.k < k_v || strcmp(S.mis.result, 'entered')
    return;                                     % the zone edge came before the decision, or the draws ended: the pass keeps the mission speed, and the log says so (t_speed NaN)
end
sp.t_speed = S.k*dt;
sp.plan = p3n_speed_plan(S.F, [1; 0], C.pass);
sp.v_pass = C.pass.v;
if C.pass.auto
    sp.v_pass = sp.plan.v_sel(1);
end
if sp.v_pass ~= v
    s_v = q.s_f + v*Tr/2 + v*(sp.t_speed - q.t_c - Tr);
    S.mis.seg(end + 1, :) = [sp.t_speed, s_v, v, sp.v_pass, abs(sp.v_pass - v)*Tr/v];
end
S.mis.gov = C.pass.err_max;
S.mis.lag = 0;
end
