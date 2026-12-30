function S = p3n_advance(S, k_end, C)
%P3N_ADVANCE The 200 Hz loop of an S5 3D flight (S5_design.md Section 1; ticket T-M): from step S.k to step k_end, or
%   until a stop rule of S.mis.stop fires (P3N_CHECK). One controller step = the refactored loop of P3_MISSION:
%   reference (P3N_REF), the controller on the flyer's own estimate (P3N_FLYER_NAV; in mode 'truth' on the truth, for
%   the parity test of the loop), the Dryden gust once per controller step, the truth RK4 substeps in the wind of
%   each substep (the measured segment 1:1 in time, linear between samples, as the 2D runs: P3N_WIND_AT), the
%   sensors (P3N_SENSORS, truth enters only there) and the flyer's step (P3N_FLYER_STEP).
%   S = P3N_ADVANCE(S, k_end, C), S and C from P3N_SETUP. The 1 Hz trace S.tr (t, p, v, tilt, wind, p_ref, and the
%   flyer's own pf, vf) is written at the start of every step whose index is a multiple of the log step, as P3_MISSION.
%   S.out becomes true when the flyer's horizontal error exceeds C.M.e_stop (checked at the 1 Hz log); advance then returns at once.
%   With S.mis.gov (stage SPEED only) the reference clock is t - S.mis.lag: it waits for the drone as PX4's trajectory generator does.
%   The mission zone edge S.mis.s_e is the true x(1) at the step k_loss. Reads the flyer only through P3N_FLYER_NAV.
dt = C.dt;
ns = C.ns;
h = C.h;
g = C.p.g;
flyer = strcmp(C.mode, 'flyer');
gov = isfield(S.mis, 'gov');                % stage SPEED: the final pass's reference waits for a drone that falls behind; no other flight has the field
while S.k < k_end && ~S.out
    assert(S.k < C.nk_draw, 'p3n_advance:draws', 'step %d outlasts the noise draws (%d steps): raise cfg.T_draw / n3.mis.T_extra', ...
        S.k + 1, C.nk_draw);
    k0 = S.k;
    t = k0*dt;
    R = quat2rot_hamilton(S.x(7:10));
    tr = t;
    if gov
        tr = t - S.mis.lag;
    end
    rr = p3n_ref(tr, S.mis, C);
    if flyer
        nav = p3n_flyer_nav(S.F);
    else
        nav = struct('p', S.x(1:3), 'v', S.x(4:6), 'R', R, 'om', S.x(11:13), 'wind', C.wm, 'dm', C.pl);
    end
    if gov
        % PX4 v1.15.4 PositionSmoothing.cpp:277-293: the trajectory's clock slows with the position error (the flyer's own) and stops at MPC_XY_ERR_MAX,
        % unless the drone is ahead of its reference
        eg = rr.p(1:2) - nav.p(1:2);
        if eg.'*rr.v(1:2) >= 0
            S.mis.lag = S.mis.lag + min(norm(eg)/S.mis.gov, 1)*dt;
        end
    end
    if mod(k0, C.n_log) == 0
        j = S.ntr + 1;
        S.ntr = j;
        S.tr.t(j) = t;
        S.tr.p(:, j) = S.x(1:3);
        S.tr.v(:, j) = S.x(4:6);
        S.tr.tilt(j) = acos(min(R(3, 3), 1));
        S.tr.wind(:, j) = S.wtot;
        S.tr.p_ref(:, j) = rr.p;
        if flyer
            S.tr.pf(:, j) = nav.p;
            S.tr.vf(:, j) = nav.v;
            % the flight ends once the flyer is beyond e_stop (2D: wpn_simulate.m:1568, 1709; 2D also needs its E0 shadow beyond)
            if norm(S.x(1:2) - nav.p(1:2)) > C.M.e_stop
                S.out = true;
                return;
            end
        end
    end
    [w_cmd, info] = p3_controller(nav, rr, C.mp.c, C.pl_ctrl, g);
    S.nsat = S.nsat + info.tilt_sat;
    S.ncl = S.ncl + info.clamp;
    % Dryden gust, one step per controller step (vertical channel only is used where the segment is measured)
    if C.gust_on
        S.kg = S.kg + 1;
        V = max(norm(S.x(4:6) - C.wm), C.wd.V_min);
        if isnan(S.Vd) || abs(V - S.Vd) > C.p3.wind.V_rel_step*S.Vd
            S.Dd = dryden3_disc(V, dt, C.wd);
            S.Vd = V;
        end
        S.xg = S.Dd.Phi*S.xg + S.Dd.L*C.D.Ngust(:, S.kg);
        S.wg = C.Rw*(S.Dd.C*S.xg);
    end
    % truth wind of each substep: mean + Dryden (B3), or the segment at t = k dt + h i (2D), vertical per source
    if isempty(C.W)
        wsub = repmat(C.wm + S.wg, 1, ns);
    else
        wsub = p3n_wind_at(C.W, t + h*(1:ns));
        if strcmp(C.W.vert, 'dryden')
            wsub(3, :) = S.wg(3);
        end
    end
    for i = 1:ns
        if i < ns || ~flyer
            S.x = p3_truth_step(S.x, w_cmd, wsub(:, i), C.pl, g, h);
        else
            [S.x, S.f] = p3_truth_step(S.x, w_cmd, wsub(:, i), C.pl, g, h);
        end
    end
    S.wtot = wsub(:, ns);
    if C.oracle
        S.whist(:, mod(k0, C.nlp) + 1) = S.wtot;      % stage C0: the truth wind of the step, for the oracle's low-pass
        S.nwh = min(S.nwh + 1, C.nlp);
    end
    S.k = k0 + 1;
    if C.mis_on && S.k == C.k_loss
        S.mis.s_e = S.x(1);                 % zone edge: the true along-track position at t_loss
    end
    if flyer
        [sens, S.Ss] = p3n_sensors(S.Ss, S.x, S.f, S.k, C.D, C.sc);
        orc = [];
        if C.oracle
            orc = p3n_orc(S, C);            % stage C0: the oracle flyers' separate truth argument ([] before the final-pass entry); real flyers get []
        end
        S.F = p3n_flyer_step(S.F, sens, orc);
        if S.k == C.k_loss
            S.L = p3n_log(S.L, S, C, 'loss');
        elseif S.k > C.k_loss && mod(S.k - C.k_loss, C.n_log) == 0
            S.L = p3n_log(S.L, S, C, 'sample');         % 1 Hz from the first loss, as the 2D env log (wpn_simulate.m:1521)
        end
    end
    if ~isempty(S.mis.stop)
        [S, done] = p3n_check(S, C, S.k);
        if done
            if flyer && strcmp(S.mis.result, 'entered')
                S.L = p3n_log(S.L, S, C, 'entry');
            end
            return;
        end
    end
end
end
