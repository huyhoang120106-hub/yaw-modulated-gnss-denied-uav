function [E, em] = e3g_post_ref_v2(E, x, acc, zv, k, k_loss, ge, dt, em)
%   TEST FIXTURE: verbatim copy of estimator/e3g_post.m at bc4bb72 (E2 v2 base, before the L28 flag), renamed. test_e3g_v3 REF compares the live e3g_post with the flag off against it, bit for bit. Never edit.
%E3G_POST Stage S5, ticket T-Q (S5_design.md Section 7 Q): E1G_POST for the e3x flyers, horizontal part: the E2 wind law
%   identified in flight from the filter's own observed wind, and the calibration window of the drag fit. Only the subset
%   that the 3D flyers (e2cm, e0cm) use is ported: block means, the GNSS velocity samples, the calibration window
%   (g.cal_post, set by the mission), E2 with the observed wind (g.e2, g.e2_obs), g.e2_apply, the re-made samples after a
%   calibration, the sm fit (E3_DRAGFIT_SM) with the batch fit as fallback (E3_DRAGFIT), g.gust_update. NOT ported: the 2D-only
%   switches (oracles, e1k, e1j, rehearsals, cal_sig_set, BR), the E1g gust statistic and E1h's structure function (g.wfit),
%   the calibration before the loss (g.cal_pre must be false); the vertical law waits for Q1.
%   With g.e2 false (the competitors iaer / vb): no E2 samples and no law update, the calibration window and fit only.
%   [E, em] = E3G_POST(E, x, acc, zv, k, k_loss, ge, dt, em): x the nominal state (40) AFTER the step, acc (3 x 1) the body
%   accelerometer sample (x, y used), zv (3 x 1 NED GNSS velocity, NaN between fixes), k the step, k_loss the step the flyer's
%   own outage began (Inf while the fixes are there), ge the fix interval in steps, dt the step, em the flyer's model.
%   Index map (E1G_POST -> e3x nominal): heading x(7) -> R_hat from the quaternion x(7:10); bias x(8:9) -> x(11:12); mean wind
%   x(13:14) -> x(17:18); gust x(15:16) -> x(19:20); drag scale x(22:23) -> x(29:30); the law writes em.sig_h, tau_h, q_wbar
%   (floored as E1G_POST does) instead of oc.Qd. The body x, y air velocity of a sample is E3_AIR_VELOCITY with the filter's
%   own body z airspeed; the observed horizontal wind is zv(1:2) - (R_hat [va; vbz])(1:2), R_hat at the fix.
%   Calibration data: E.Uc (3 x n GNSS velocity), E.Rc (3 x 3 x n R_hat), E.Ac, E.Wc, E.Tc; E.cal_new true once at the first
%   step at or after the window's end (the caller applies E.cal with E3G_CAL_APPLY). Nothing is accumulated from k_loss on.
t = k*dt;
g = E.g;
e2 = isfield(g, 'e2') && g.e2;          % E2 sampling and law (the e2cm / e0cm flyers); false: the calibration window only (the T-A competitors)
assert(~e2 || (isfield(g, 'e2_obs') && g.e2_obs), 'e3g_post:e2', 'g.e2 needs g.e2_obs in e3g_post');
assert(e2 || (isfield(g, 'gust_update') && ~g.gust_update), 'e3g_post:gust', 'without g.e2, g.gust_update must be false');
assert(~(isfield(g, 'cal_pre') && g.cal_pre), 'e3g_post:cal_pre', 'the calibration before the loss is not ported (g.cal_pre must be false)');
docal = isfield(g, 'cal') && g.cal;
cw = [Inf, Inf];
if docal && isfield(g, 'cal_post') && ~isempty(g.cal_post)
    cw = g.cal_post;
end
if k >= k_loss || t < g.t0
    return;
end
ix = em.ix;
sh = numel(ix.nq) - numel(ix.th);       % nominal index = error index + sh for the states after the attitude
R = quat2rot_hamilton(x(ix.nq));
inw = t >= cw(1) && t < cw(2);
ing = t >= g.t0 && ~inw;                % gust window (else: calibration window)
if docal && t >= cw(2) && ~E.cal_pd
    E.cal = [];
    if isfield(g, 'cal_method') && strcmp(g.cal_method, 'sm') && ~isempty(E.e2_law)
        % stage DS: over the whole series, the wind a time-varying unknown held by E2's own law
        E.cal = e3_dragfit_sm(E.Uc, E.Rc, E.Ac, g, E.e2_law, E.Tc, mean(E.Wc, 2), sqrt(max(E.dn, g.s_nom2)/ge));
    end
    if isempty(E.cal) || ~E.cal.ok
        Wf = [];
        if isfield(g, 'cal_wind') && strcmp(g.cal_wind, 'filter')
            Wf = E.Wc;
        end
        E.cal = e3_dragfit(E.Uc, E.Rc, E.Ac, g, Wf);
    end
    E.cal.dat = struct('U', E.Uc, 'R', E.Rc, 'A', E.Ac, 'W', E.Wc, 't', [cw(1), t], 'Tc', E.Tc, ...
        'sa', sqrt(max(E.dn, g.s_nom2)/ge), 'law', E.e2_law);       % its data (logged for diagnosis)
    E.cal_new = true;
    E.cal_pd = true;
    if E.cal.ok
        E.e2_remake = true;     % samples made with the old drag model are re-made at the next law update
    end
end
E.as = E.as + acc(1:2);
E.nb = E.nb + 1;
ba = x(ix.ba + sh);
kd = x(ix.kd + sh);
if all(isfinite(zv))
    E.kf = k;
    E.Rf = R;
    E.un = zv(:);
    E.wf = x(ix.wbar + sh) + x(ix.wg(1:2) + sh);    % the filter's own wind estimate at this fix (cal_wind 'filter')
end
if mod(k - ge/2 + 1, ge) == 0
    if E.nb == ge && isfinite(E.kf)
        tf = E.kf*dt;
        if tf >= cw(1) && tf < cw(2)
            E.Uc(:, end + 1) = E.un;
            E.Rc(:, :, end + 1) = E.Rf;
            E.Ac(:, end + 1) = E.as/E.nb;
            E.Wc(:, end + 1) = E.wf;
            E.Tc(end + 1) = tf;         % the fix's time (E3_DRAGFIT_SM)
        end
        if e2 && tf >= g.t0 && tf >= E.e2_tl + g.e2_dt - dt/2
            % E2 v2: the OBSERVED wind at this fix: the GNSS velocity minus the air velocity that the filter's own drag
            % model gives for the block-mean specific force (accelerometer minus the bias estimate), rotated by R_hat at the fix
            vb = R.'*(x(ix.nv) - ([x(ix.wbar + sh); x(ix.nwz)] + x(ix.wg + sh)));
            vbz = vb(3);                % the filter's own body z airspeed
            va = e3_air_velocity(E.as/E.nb - ba(1:2), em.dm, em.m, kd, vbz, E.e2_va, g);
            if all(isfinite(va))
                E.e2_va = va;
                E.e2_tl = tf;
                E.e2_t(end + 1) = tf;
                E.e2_W(:, end + 1) = E.un(1:2) - E.Rf(1:2, :)*[va; vbz];
                E.e2_F(:, end + 1) = E.as/E.nb;     % what the sample was made of, to re-make it with a later drag model and bias
                E.e2_U(:, end + 1) = E.un;
                E.e2_R(:, end + 1) = E.Rf(:);
                E.e2_Z(end + 1) = vbz;
            end
        end
    end
    E.as = [0; 0];
    E.nb = 0;
    E.kf = NaN;
end
if e2 && ing && (~isfield(g, 'gust_update') || g.gust_update) && t >= g.t0 + g.T_min && t >= E.tu + g.T_upd
    E.tu = t;
    % E2 (PLAN_v5): the wind law of the last e2_win s of its own wind estimates (E2_WIND_LAW) sets the gust state (sigma, T) and
    % the mean wind's random walk (q); frozen from the loss on
    kw = E.e2_t >= t - g.e2_win;
    E.e2_t = E.e2_t(kw);
    E.e2_W = E.e2_W(:, kw);
    E.e2_F = E.e2_F(:, kw);
    E.e2_U = E.e2_U(:, kw);
    E.e2_R = E.e2_R(:, kw);
    E.e2_Z = E.e2_Z(kw);
    % the calibration that just came out is applied by the caller only AFTER this call (P3N_FLYER_STEP: E.cal_new), and the first update
    % after the window is due at that same step: the re-make waits for the next update, which sees the calibrated model
    remake = (isfield(g, 'e2_reobs') && g.e2_reobs) || (E.e2_remake && ~E.cal_new);
    if remake
        % every kept sample re-made with the CURRENT drag model, drag scale and bias (every E2 at the first update after a
        % calibration), so samples taken before it do not differ from later ones by the old model's or the old bias's error
        va = E.e2_va;
        for i = 1:numel(E.e2_Z)
            va = e3_air_velocity(E.e2_F(:, i) - ba(1:2), em.dm, em.m, kd, E.e2_Z(i), va, g);
            if all(isfinite(va))
                Ri = reshape(E.e2_R(:, i), 3, 3);
                E.e2_W(:, i) = E.e2_U(1:2, i) - Ri(1:2, :)*[va; E.e2_Z(i)];
            end
        end
        E.e2_remake = false;
    end
    law = e2_wind_law(E.e2_t, E.e2_W, g);
    if ~isempty(law)
        E.e2_law = law;
        E.n_id = E.n_id + 1;                % counted for the S5 log (checks C3a / C3b)
    end
    if ~isempty(law) && (~isfield(g, 'e2_apply') || g.e2_apply)
        % e2_apply false = the law is identified (logged, and used by the drag calibration as E2's) but NOT used by the
        % filter, whose wind slots stay nominal (ablation e0cm)
        E.s = law.sig;
        E.Tg = law.T;
        em.sig_h = max(law.sig, g.sig_floor);
        em.tau_h = law.T;
        em.q_wbar = max(law.q, g.e2_qfloor);
        E.n_app = E.n_app + 1;
    end
end
end
