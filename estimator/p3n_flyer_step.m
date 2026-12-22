function F = p3n_flyer_step(F, sens, orc)
%P3N_FLYER_STEP One 200 Hz step of a flyer (S5_design.md Section 1; ticket T-M).
%   F = P3N_FLYER_STEP(F, sens): sens as P3N_SENSORS (t, k, gyro (3), acc (3), head, zb ([] or 1), zg ([] or 3),
%   zv ([] or 3)). Dispatches on F.kind. For 'e3x' the step is E3X_STEP, for 'akf3' AKF3_STEP; the body rate of the corrected gyro is kept
%   for the controller (E3X_DYN, as P3_MISSION keeps om_e). Sensor samples only.
%   F = P3N_FLYER_STEP(F, sens, orc): the third argument is the ORACLE's truth read (stage C0, P3N_ORC), accepted ONLY by a flyer of kind
%   'e3o' (E3O_STEP); with F.em.vel_fuse (E2 v2 base, set by P3N_FLYER_MAKE from fc.vel) the e3x / akf3 step is E3X_STEP_V2 / AKF3_STEP_V2
%   (the GNSS velocity sens.zv fused too); without the field the old steps run unchanged. With F.em.strapdown (E2 v5, flyers e2cm5 / e0cm5, set by P3N_FLYER_MAKE from fc.strap) the e3x step is E5X_STEP (strapdown prediction) and the body rate comes from E5X_DYN; without the field every older flyer runs its old code path line for line (tests/test_e5x.m O). An akf3 flyer with it (iaer5 ... vbt5) runs AKF5_STEP and needs F.em.vel_fuse; an e3o flyer with it (e2oi5, e2of5) runs E5X_STEP, then E3O_STEP. A flyer of any other kind that is handed a non-empty orc errors with id p3n_flyer_step:orc (CLAUDE.md rule 5).
if nargin < 3
    orc = [];
end
if ~isempty(orc) && ~strcmp(F.kind, 'e3o')
    error('p3n_flyer_step:orc', 'a flyer of kind "%s" must not be handed the truth (orc is for the oracle flyers only)', F.kind);
end
switch F.kind
    case {'e3x', 'akf3', 'e3o'}
        if ~isempty(F.post)
            [F.post, F.em] = e3g_pre(F.post, sens.acc, F.em);       % noise awareness before the step (E1G_PRE)
        end
        vel = isfield(F.em, 'vel_fuse') && F.em.vel_fuse;       % E2 v2 base (flyers e2cm2 ...): the GNSS velocity is fused as well; absent in every older flyer
        strap = isfield(F.em, 'strapdown') && F.em.strapdown;     % strapdown prediction (e2cm5, e0cm5; iaer5 ... vbt5); absent in every older flyer
        if strap && ~(strcmp(F.kind, 'e3x') || (any(strcmp(F.kind, {'akf3', 'e3o'})) && vel))
            error('p3n_flyer_step:strap', 'the strapdown base (em.strapdown) is built for kind e3x, and for akf3 / e3o with the GNSS velocity fused, not "%s" (vel_fuse %d)', F.kind, vel);
        end
        if strcmp(F.kind, 'akf3')
            % IAE-R / VB-AKF on the e3x core (T-A): the same prediction, the measurement update in adaptive groups
            if strap
                [F.x, F.P, F.A, F.info] = akf5_step(F.x, F.P, sens.gyro, sens.acc, sens.head, sens.zb, sens.zg, sens.zv, F.em, F.A);   % the competitors on E2 v5's base
            elseif vel
                [F.x, F.P, F.A, F.info] = akf3_step_v2(F.x, F.P, sens.gyro, sens.acc, sens.head, sens.zb, sens.zg, sens.zv, F.em, F.A);
            else
                [F.x, F.P, F.A, F.info] = akf3_step(F.x, F.P, sens.gyro, sens.acc, sens.head, sens.zb, sens.zg, F.em, F.A);
            end
        elseif strap
            [F.x, F.P, F.info] = e5x_step(F.x, F.P, sens.gyro, sens.acc, sens.head, sens.zb, sens.zg, sens.zv, F.em);   % E2 v5: strapdown prediction, drag as a measurement
        else
            if vel
                [F.x, F.P, F.info] = e3x_step_v2(F.x, F.P, sens.gyro, sens.acc, sens.head, sens.zb, sens.zg, sens.zv, F.em);
            else
                [F.x, F.P, F.info] = e3x_step(F.x, F.P, sens.gyro, sens.acc, sens.head, sens.zb, sens.zg, F.em);
            end
        end
        if strap
            [~, ~, F.om] = e5x_dyn(F.x, sens.gyro, sens.acc, F.em);
        else
            [~, ~, F.om] = e3x_dyn(F.x, sens.gyro, sens.acc, F.em);
        end
        if ~isempty(F.post)
            % the E2 post block after the step: block means from sens.zv, the calibration window, the law update. The flyer's own
            % outage start F.kl comes from its missed fixes at the epochs (it does not know the true loss time)
            ge = F.em.gnss_every;
            if mod(sens.k, ge) == 0
                if isempty(sens.zg)
                    if isinf(F.kl)
                        F.kl = sens.k;
                    end
                else
                    F.kl = Inf;
                end
            end
            zv = NaN(3, 1);
            if ~isempty(sens.zv)
                zv = sens.zv(:);
            end
            [F.post, F.em] = e3g_post(F.post, F.x, sens.acc, zv, sens.k, F.kl, ge, F.em.dt, F.em);
            if F.post.cal_new
                F.post.cal_new = false;
                [F.x, F.P, F.em] = e3g_cal_apply(F.x, F.P, F.em, F.post.cal);
            end
        end
        if strcmp(F.kind, 'e3o')
            F = e3o_step(F, sens, orc);     % stage C0: the oracle's one read and the future wind (the only truth a flyer sees)
        end
    case 'e3p'
        [F.x, F.P, F.s, F.info] = e3p_step(F.x, F.P, F.s, sens, F.em);      % T-e0p1: the PX4 EKF2 v1.15.4-class filter
        F.om = F.s.om;
    otherwise
        error('p3n_flyer_step:kind', 'unknown flyer kind "%s"', F.kind);
end
F.k = F.k + 1;
end
