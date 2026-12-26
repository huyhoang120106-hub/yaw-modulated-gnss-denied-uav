function F = p3n_flyer_make(name, p, p3, c, fc, sens0)
%P3N_FLYER_MAKE One flyer of an S5 3D flight (S5_design.md Section 1; ticket T-M): a struct F built from a named
%   configuration. The mission sees a flyer only through P3N_FLYER_MAKE / _STEP / _NAV / _LOG.
%   F = P3N_FLYER_MAKE(name, p, p3, c, fc, sens0)
%     name   configuration name (P3N_FLYERS)
%     p, p3, c   params of the run (p after WPN_SK8PX4, p3 after P3_SK8PX4, c = SK8_PX4_PARAMS)
%     fc     P3N_FLYERS(name, p, p3) completed by P3N_SETUP with what the estimator may know: fc.n3e (= n3.e3x, the
%            estimator side of P3N_PARAMS), fc.u_drag (3 x 1) and fc.u_gust (2 x 1) in [-1, 1] (the estimator's own
%            model errors, as E3_MODEL), fc.wbar_nom (3 x 1) and fc.sigma_nom (the nominal wind it is given)
%     sens0  first sensor sample (struct acc (3), head, zb, zg), taken at hover before the first step
%   Kinds: 'e3x' (the extended E0-3D core, built); 'e3o' (stage C0: e3x with the oracle block F.o, E3O_INIT); 'akf3' (IAE-R / VB on the e3x core, ticket T-A, F.A the adaptive block); 'e3p' is not built yet.
%   F.kind, F.name, F.k (steps done), F.om (body rate used by the controller), F.info (last step), F.post (the E2
%   post block, empty without fc.post), F.kl. Only sensor samples and the flyer's own model enter: no simulator state.
F.kind = fc.kind;
F.name = name;
F.k = 0;
F.info = [];
F.post = [];            % the E2 post block (E3G_POST_INIT) of the e3x kind when the configuration has fc.post
F.akf_set = [];         % the settings an akf3 flyer was built with (P3N_FLYER_LOG), empty for the other kinds
F.kl = Inf;             % the step the flyer's own GNSS outage began (Inf while the fixes are there), from its own missed fixes
switch fc.kind
    case {'e3x', 'akf3', 'e3o'}
        em = e3x_model(p, c, p3, fc.u_drag, fc.u_gust, fc.wbar_nom, fc.sigma_nom, fc.n3e, fc.em);
        if isfield(fc, 'wlaw')
            em = const_law(em, fc.wlaw);    % run fc: a rival's constant wind law (P3N_WLAW), from the start of the flight
        end
        if isfield(fc, 'kd_sig0')
            % the rival Crocoll (crc5, crc5n, crc5x; CRC_criteria.md): the drag scale is an estimated state from take-off on; absent in every other flyer
            if ~(strcmp(fc.kind, 'e3x') && isfield(fc, 'strap') && fc.strap)
                error('p3n_flyer_make:kd_sig0', 'the estimated drag scale is built for kind e3x on the strapdown base (flyer %s)', name);
            end
            em = e5x_kd_free(em, fc.kd_sig0);
        end
        if isfield(fc, 'base')
            name = fc.base;                 % the variants of the run fc: the adaptive block's settings are the base flyer's (F.name keeps the variant's name)
        end
        [F.x, F.P] = e3x_init(sens0.acc, sens0.head, sens0.zb, sens0.zg, em);
        bname = name;
        if isfield(fc, 'vel') && fc.vel
            % E2 v2 base (flyers e2cm2 ... vbt2, fc.vel true): the GNSS velocity is fused as well (E3X_STEP_V2 / AKF3_STEP_V2). Its variance
            % comes from the receiver's reported speed accuracy sacc and the vertical factor of the PX4 port's own settings (E3P_MODEL:
            % vs = sacc, [vs^2; vs^2; (vz_factor vs)^2], floor r_floor^2), handed in as fc.n3p; the per-flight true velocity noise is never read
            n3p = fc.n3p;
            vs = n3p.sacc;
            em.vel_fuse = true;
            em.R_vel = max([vs^2; vs^2; (n3p.vz_factor*vs)^2], n3p.r_floor^2);
            bname = name(1:end - 1);        % the configuration's base name (e2cm2 -> e2cm), for the competitors' settings below
        end
        if isfield(fc, 'strap') && fc.strap
            em.strapdown = true;            % the strapdown prediction (E5X_STEP for e2cm5 / e0cm5, E2v5_design.md; AKF5_STEP for iaer5 ... vbt5); absent in every older flyer
        end
        F.em = em;
        F.em0 = p3n_flyer_emv(em, F.P);     % the filter's settings at the build, for the S5 log
        F.om = zeros(3, 1);
        if isfield(fc, 'post') && ~isempty(fc.post)
            % the settings of the E2 post block: the 2D estimator settings (E1G_PARAMS, which needs experiments/p2 on the path)
            % completed by the configuration's fc.post
            w = wpr_params(p);
            w.t_straight = fc.t_straight;       % this flight's own straight leg, as P3N_SETUP's w
            g = e1g_params(p, w);
            fo = fieldnames(fc.post);
            for i = 1:numel(fo)
                g.(fo{i}) = fc.post.(fo{i});
            end
            if isfield(g, 'e2_v3') && g.e2_v3
                % E2 v3 (L28 fix): sigma_w / sigma_u of the MIL-F-8785C low-altitude Dryden model at the flight altitude, the leaked vertical wind's intensity
                % per horizontal intensity (E2_V3_NOISE). The altitude is the flight's own (P3_MISSION_PARAMS mp.alt = p3.wind.altitude); the model
                % constants are the specification's
                g.v3_Lw = p3.wind.altitude;   % [m] SOURCE: MIL-F-8785C low altitude, vertical scale length L_w = h (config/p3_wind_case.m:19), T_w = L_w / V (wind/dryden3_disc.m:23)
                [~, g.v3_wratio] = mil_low_altitude(p3.wind.altitude, p3.wind.mil);   % [-] SOURCE: MIL-F-8785C sigma_w/sigma_u = (0.177 + 0.000823 h)^0.4, h in ft (wind/mil_low_altitude.m:8-9; config/params_default.m:75-78)
            end
            F.post = e3g_post_init(g, em);
        end
        if strcmp(fc.kind, 'e3o')
            F.o = e3o_init(fc.oracle);      % stage C0: the oracle block (settings and log); its truth arrives only through P3N_FLYER_STEP's argument orc
        end
        if strcmp(fc.kind, 'akf3')
            % the noise-adaptive block of the competitor (T-A): settings of AKF_PARAMS, scaled by AKF_MEMORY, read per the name
            % the names iaer100 / iaert100 (S6 ticket W1) are iaer / iaert with the memory scale of their configuration (fc.akf_mem = 5):
            % the settings are built from the base name. For an IAE flyer only the window follows the memory scale: AKF_MEMORY also
            % scales vb_rho, which an IAE flyer does not use, so its other settings stay those of iaer / iaert (S6_criteria Section 3 A)
            base = regexprep(bname, '100$', '');
            a0 = akf_params();
            a = akf_memory(a0, fc.akf_mem);
            if any(strcmp(base, {'iaer', 'iaert'}))
                a.vb_rho = a0.vb_rho;
            end
            s = akf3_settings(base, a, em);
            F.A = akf3_init(s, diag([em.R_acc(:); em.R_head]), em.R_baro, em.R_gnss, em.ix.n);
            % the settings as built, and the window the built state holds (NaN for VB: no window), for the S6 check A
            F.akf_set = s;
            F.akf_set.N_used = NaN(3, 1);
            if strcmp(s.mode, 'iaer')
                F.akf_set.N_used = [F.A.am.N; F.A.b.N; F.A.g.N];
            end
            F.akf_set.dt = em.dt;
            F.akf_set.baro_every = em.baro_every;
            F.akf_set.gnss_every = em.gnss_every;
        end
    case 'e3p'
        % the PX4 EKF2 v1.15.4-class baseline (T-e0p1): only fc.n3p (= n3.e3p), fc.n3p_over and the estimator's drag draw enter
        em = e3p_model(p, c, p3, fc.u_drag, fc.n3p, fc.n3p_over);
        [F.x, F.P, F.s] = e3p_init(sens0.acc, sens0.head, sens0.zg, sens0.zb, em);
        F.em = em;
        F.em0 = p3n_flyer_emv([], []);      % e3p has no gust model or vertical slots
        F.om = zeros(3, 1);
        if isfield(fc.n3p_over, 'cal') && fc.n3p_over.cal
            % the in-flight drag calibration (director 2026-12-13): the settings of the e3x flyers' fit (E1G_PARAMS, batch fit, the
            % filter's own wind per fix), the window set by the mission (P3N_FLYER_CAL)
            w = wpr_params(p);
            w.t_straight = fc.t_straight;
            gc = e1g_params(p, w);
            gc.cal_wind = 'filter';
            F.s.cal = e3p_cal([], 'init', gc, em);
        end
    otherwise
        error('p3n_flyer_make:kind', 'unknown flyer kind "%s"', fc.kind);
end
end

function em = const_law(em, w)
% the constant horizontal wind law w (some of sig, T, q) in place of the E0 values; the prior variance of the gust slots follows sig (E3_MODEL: P0 = sig_h^2)
if isfield(w, 'sig')
    em.sig_h = w.sig;
    ig = em.ix.wg(1:2);
    em.P0(ig, ig) = w.sig^2*eye(2);
end
if isfield(w, 'T')
    em.tau_h = w.T;
end
if isfield(w, 'q')
    em.q_wbar = w.q;
end
end
