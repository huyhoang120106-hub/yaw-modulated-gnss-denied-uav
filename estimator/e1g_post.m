function E = e1g_post(E, x, acc, zv, k, k_loss, ge, dt, gust_tau)
%E1G_POST Estimator E1g, block 2 (E1_gates.md): gust intensity measured online in the GNSS phase from
%   the GNSS velocity zv (NED, NaN between fixes) and the filter's own air velocity, bias estimate and
%   heading (x after the step; requirement 3), with the G1 statistic (E1G_GUST); every E.g.T_upd s
%   from E.g.t0 + E.g.T_min on, the gust-state process noise is set to the measured intensity.
%   Blocks: the fix at step m ge owns the steps m ge - ge/2 .. m ge + ge/2 - 1 (as G1_STAT, at the
%   filter rate); the bias estimate enters as its window mean (the mean of f, hence m_x, is unchanged).
%   Nothing is accumulated or updated from k_loss on (the gust model then stays as set).
%   Stage DR (E.g.cal true): from E.g.tc0 to E.g.t0 the same blocks (GNSS velocity in NED, heading, raw
%   accelerometer) are kept for the drag calibration; at the first step at or after t0, E1G_DRAGFIT
%   runs once and E.cal is set (E.cal_new true: the caller applies it to E.em, the state and E.g).
%   E.g.gust_update false (stage G3b competitors): no gust measurement; the gust model stays nominal.
%   Stage NM: E.g.cal_pre false: no calibration before the loss (no window, no fit; the nominal drag stays);
%   E.g.cal_post = [t_a, t_b] (set by the mission after the return): the blocks in that window go to the
%   calibration (not to the gust measurement), and at the first step at or after t_b E1G_DRAGFIT runs once on
%   them (E.cal_new true, as above). E.g.cal_wind 'filter' (stage NM, the user 2026-11-24): the fit takes, at each
%   fix, the filter's OWN wind estimate (static + gust state, x(13:14) + x(15:16) at that fix) instead of a free
%   constant wind, i.e. the drag law is fitted and its form chosen as the filter will use it (E1G_DRAGFIT, wind W).
%   Default 'free': the earlier fit (a free constant wind).
t = k*dt;
g = E.g;
docal = isfield(g, 'cal') && g.cal;
docal_pre = docal && ~(isfield(g, 'cal_pre') && ~g.cal_pre);
cw = [Inf, Inf];
if docal && isfield(g, 'cal_post') && ~isempty(g.cal_post)
    cw = g.cal_post;
end
if k >= k_loss || t < g.t0 && ~(docal_pre && t >= g.tc0)
    return;
end
R = rot2d(x(7));
inw = t >= cw(1) && t < cw(2);
ing = t >= g.t0 && ~inw;            % gust window (else: calibration window)
if docal && t >= cw(2) && ~(isfield(E, 'cal_pd') && E.cal_pd)
    E.cal = [];
    if isfield(g, 'cal_method') && strcmp(g.cal_method, 'sm') && isfield(E, 'e2_law') && ~isempty(E.e2_law)
        % stage DS (DS_criteria.md): over the whole series, the wind a time-varying unknown held by E2's own law
        E.cal = e1g_dragfit_sm(E.Uc, E.Pc, E.Ac, g, E.e2_law, E.Tc, mean(E.Wc, 2), ...
            sqrt(max(E.dn, g.s_nom2)/ge));   % its own block-mean white scatter (as E1G_DRAGFIT_FEM's)
    end
    if isempty(E.cal) || ~E.cal.ok
        E.cal = e1g_dragfit(E.Uc, E.Pc, E.Ac, g, wfix(E, g));   % stage NM: the calibration after the return
    end
    if isfield(g, 'cal_sig_floor') && g.cal_sig_floor && E.cal.ok
        E.cal.sig_rel(:) = g.sig_floor_rel;   % stage YD (diagnosis): the floor uncertainty, as O-drag's
    end
    if isfield(g, 'cal_sig_set') && isfinite(g.cal_sig_set) && E.cal.ok
        E.cal.sig_rel(:) = g.cal_sig_set;     % stage KS (KS_criteria.md): the claimed uncertainty swept
    end
    E.cal.dat = struct('U', E.Uc, 'P', E.Pc, 'A', E.Ac, 'W', E.Wc, 't', [cw(1), t]);   % its data (logged for diagnosis)
    % stage CF (CF_criteria.md): everything E1G_DRAGFIT_SM was given, so the fit can be re-run offline on the flight's data
    E.cal.dat.Tc = E.Tc;
    E.cal.dat.sa = sqrt(max(E.dn, g.s_nom2)/ge);
    E.cal.dat.law = [];
    if isfield(E, 'e2_law')
        E.cal.dat.law = E.e2_law;
    end
    if isfield(E, 'f8_log')
        E.cal.dat.f8 = E.f8_log;     % stage CF method 2: per loop, its half width, the claim after it, the samples
    end
    E.cal_new = true;
    E.cal_pd = true;
    if isfield(g, 'e2') && g.e2 && E.cal.ok
        % review: samples made with the old drag model (and, with BR, the old bias) would step against later ones
        % inside E2's window and inflate q / sigma. The whole window (e2_win) is kept and every sample is re-made
        % with the new drag model and the bias of that time at the next law update (from its raw block mean)
        E.e2_remake = true;
    end
end
if ing
    if docal_pre && isempty(E.cal)
        if isfield(g, 'cal_method') && strcmp(g.cal_method, 'fem')
            % stage O4, E1i: filter-error method (time-varying wind; E1G_DRAGFIT_FEM); the block-mean white
            % variance from the filter's own accelerometer white-noise estimate (E1G_PRE), floored at nominal
            E.cal = e1g_dragfit_fem(E.Uc, E.Pc, E.Ac, max(E.dn, g.s_nom2)/ge, g);
        else
            E.cal = e1g_dragfit(E.Uc, E.Pc, E.Ac, g, wfix(E, g));
        end
        E.cal_new = true;
    end
    E.sv = E.sv + R.'*(x(3:4) - x(13:14) - x(15:16));
    E.sb = E.sb + x(8:9);
    E.ns = E.ns + 1;
end
E.as = E.as + acc;
E.nb = E.nb + 1;
if all(isfinite(zv))
    E.kf = k;
    E.uf = R.'*zv;
    E.un = zv;
    E.pf = x(7);
    E.wf = x(13:14) + x(15:16);     % the filter's own wind estimate at this fix (stage NM, cal_wind 'filter')
    if isfield(g, 'e2') && g.e2 && ~(isfield(g, 'e2_obs') && g.e2_obs) && t >= E.e2_tl + g.e2_dt - dt/2
        E.e2_tl = t;                % E2: its own wind estimate, once a second at a fix (GNSS phase only)
        E.e2_t(end + 1) = t;
        E.e2_W(:, end + 1) = E.wf;
    end
end
if mod(k - ge/2 + 1, ge) == 0
    if E.nb == ge && isfinite(E.kf)
        tf = E.kf*dt;
        if tf >= g.t0 && ~(tf >= cw(1) && tf < cw(2))
            E.T(end + 1) = E.kf*dt;
            E.U(:, end + 1) = E.uf;
            E.A(:, end + 1) = E.as/E.nb;
        elseif (docal_pre && tf < g.t0) || (tf >= cw(1) && tf < cw(2))
            E.Uc(:, end + 1) = E.un;
            E.Pc(end + 1) = E.pf;
            E.Ac(:, end + 1) = E.as/E.nb;
            E.Wc(:, end + 1) = E.wf;
            E.Tc(end + 1) = tf;         % the fix's time (E1G_DRAGFIT_SM)
        end
        if isfield(g, 'e2_obs') && g.e2_obs && tf >= g.t0 && tf >= E.e2_tl + g.e2_dt - dt/2
            % E2 v2 (S3b_criteria.md): the OBSERVED wind at this fix, not the filter's smoothed estimate: the GNSS
            % velocity minus the air velocity that the filter's own drag model gives for the block-mean specific
            % force (accelerometer minus the bias estimate), rotated by the heading at the fix (E2_AIR_VELOCITY)
            va = e2_air_velocity(E.as/E.nb - x(8:9), E.em.drag, E.em.m, x(22:23), E.e2_va, g);
            if all(isfinite(va))
                E.e2_va = va;
                E.e2_tl = tf;
                E.e2_t(end + 1) = tf;
                E.e2_W(:, end + 1) = E.un - rot2d(E.pf)*va;
                if isfield(E, 'e2_Va')
                    E.e2_Va(:, end + 1) = va;   % logging only (stage WL): the air velocity behind each sample
                end
                % what the sample was made of, so it can be re-made with a later drag model and bias (E2 v4's
                % re-observation, and every E2 after a calibration): the RAW block mean, the GNSS velocity, the heading
                E.e2_F(:, end + 1) = E.as/E.nb;
                E.e2_U(:, end + 1) = E.un;
                E.e2_P(end + 1) = E.pf;
            end
        end
    end
    E.as = [0; 0];
    E.nb = 0;
    E.kf = NaN;
end
if ing && (~isfield(g, 'gust_update') || g.gust_update) && t >= g.t0 + g.T_min && t >= E.tu + g.T_upd
    E.tu = t;
    if isfield(g, 'e2') && g.e2
        % E2 (PLAN_v5): the wind law of the last e2_win s of its own wind estimates (E2_WIND_LAW) sets BOTH wind
        % slots: the gust state (sigma, T) and the mean wind's random walk (q); frozen from the loss on
        kw = E.e2_t >= t - g.e2_win;
        E.e2_t = E.e2_t(kw);
        E.e2_W = E.e2_W(:, kw);
        if isfield(E, 'e2_Va') && size(E.e2_Va, 2) == numel(kw)
            E.e2_Va = E.e2_Va(:, kw);
        end
        if size(E.e2_F, 2) == numel(kw)
            E.e2_F = E.e2_F(:, kw);
            E.e2_U = E.e2_U(:, kw);
            E.e2_P = E.e2_P(kw);
        end
        remake = (isfield(g, 'e2_reobs') && g.e2_reobs) || (isfield(E, 'e2_remake') && E.e2_remake);
        if remake && size(E.e2_F, 2) == numel(E.e2_t)
            % every kept sample re-made with the CURRENT drag model, drag scale and bias (E2 v4 always; every E2 at
            % the first update after a calibration), so samples taken before it do not differ from later ones by the
            % old model's or the old bias's error (WL_diag.md, H-cal; code review)
            va = E.e2_va;
            for i = 1:numel(E.e2_P)
                va = e2_air_velocity(E.e2_F(:, i) - x(8:9), E.em.drag, E.em.m, x(22:23), va, g);
                if all(isfinite(va))
                    E.e2_W(:, i) = E.e2_U(:, i) - rot2d(E.e2_P(i))*va;
                end
            end
            E.e2_remake = false;
        end
        law = e2_wind_law(E.e2_t, E.e2_W, g);
        if ~isempty(law)
            E.e2_law = law;
        end
        if ~isempty(law) && (~isfield(g, 'e2_apply') || g.e2_apply)
            % stage RN revision 4 (RN_criteria.md): e2_apply false = the law is identified (logged, and used by the
            % drag calibration as E2's) but NOT used by the filter, whose wind slots stay nominal (E0's): ablation e0cm
            E.s = law.sig;
            E.Tg = law.T;
            [E.em.gust_a, s_g] = gauss_markov_coeffs(dt, law.T, max(law.sig, g.sig_floor));
            E.em.gust_tau = law.T;
            E.oc.Qd(15:16, 15:16) = s_g^2*eye(2);
            E.oc.Phi0(15:16, 15:16) = E.em.gust_a*eye(2);   % the state's own exact transition
            E.oc.Qd(13:14, 13:14) = max(law.q, g.e2_qfloor)^2*dt*eye(2);
        end
        return;
    end
    if isfield(g, 'wfit') && g.wfit
        % stage O2, E1h: gust intensity AND time constant from the structure function of the measured,
        % non-detrended wind series (E1H_WIND); the gust state's decay, transition and process noise follow
        [s, Tg, wi] = e1h_wind(E.T, E.U, E.A - E.sb/E.ns, E.sv/E.ns, E.g);
        E.abst = wi.ab;
        if ~wi.ab && isfinite(s)
            E.s = s;
            E.Tg = Tg;
            [E.em.gust_a, s_g] = gauss_markov_coeffs(dt, Tg, max(s, g.sig_floor));
            E.em.gust_tau = Tg;
            E.oc.Qd(15:16, 15:16) = s_g^2*eye(2);
            E.oc.Phi0(15:16, 15:16) = E.em.gust_a*eye(2);   % the state's own exact transition
        end
        return;
    end
    [s, ab] = e1g_gust(E.T, E.U, E.A - E.sb/E.ns, E.sv/E.ns, E.g);
    E.abst = ab;
    if ~ab && isfinite(s)
        E.s = s;
        [~, s_g] = gauss_markov_coeffs(dt, gust_tau, max(s, g.sig_floor));
        E.oc.Qd(15:16, 15:16) = s_g^2*eye(2);
    end
end
end

function W = wfix(E, g)
% The wind for the drag fit: [] (free constant wind, the earlier fit) or the filter's own estimate per fix.
W = [];
if isfield(g, 'cal_wind') && strcmp(g.cal_wind, 'filter')
    W = E.Wc;
end
end
