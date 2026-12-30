function F = rf_step(F, s, fresh, dt)
%RF_STEP One 200 Hz step of a filter on a recorded flight: P3N_FLYER_STEP, with the compass used once per compass sample and not at every step (RF_criteria.md Section 12). The same rule for every filter that takes a heading.
%   F = RF_STEP(F, s, fresh, dt): fresh = a compass sample arrived in this step (s.head is made from it); dt = the step [s]. F.rf (RF_MAKE): R = variance of one compass heading, big = variance that takes it out.
switch F.kind
    case 'e3x'
        F.em.R_head = F.rf.big;
        if fresh
            F.em.R_head = F.rf.R;
        end
        F = p3n_flyer_step(F, s);
    case 'akf3'
        h = [];
        if fresh
            h = s.head;
        end
        % the lines of P3N_FLYER_STEP for this kind, with RF_AKF_STEP in place of AKF5_STEP
        if ~isempty(F.post)
            [F.post, F.em] = e3g_pre(F.post, s.acc, F.em);
        end
        [F.x, F.P, F.A] = rf_akf_step(F.x, F.P, s.gyro, s.acc, h, s.zb, s.zg, s.zv, F.em, F.A);
        [~, ~, F.om] = e5x_dyn(F.x, s.gyro, s.acc, F.em);
        if ~isempty(F.post)
            ge = F.em.gnss_every;
            if mod(s.k, ge) == 0
                if ~isempty(s.zg)
                    F.kl = Inf;
                elseif isinf(F.kl)
                    F.kl = s.k;
                end
            end
            zv = NaN(3, 1);
            if ~isempty(s.zv)
                zv = s.zv(:);
            end
            [F.post, F.em] = e3g_post(F.post, F.x, s.acc, zv, s.k, F.kl, ge, F.em.dt, F.em);
            if F.post.cal_new
                F.post.cal_new = false;
                [F.x, F.P, F.em] = e3g_cal_apply(F.x, F.P, F.em, F.post.cal);
            end
        end
        F.k = F.k + 1;
    case 'e3p'
        if ~F.rf.hd                                 % PX4 as shipped: the three-axis magnetometer at its own samples already
            F = p3n_flyer_step(F, s);
            return;
        end
        F.rf.wait = F.rf.wait || fresh;             % PX4 steps every em.sub samples: the heading waits for its next step
        if F.rf.wait
            F.em.R_hd = F.rf.R;
            F = p3n_flyer_step(F, s);
            F.rf.wait = any(F.s.hd.sc ~= 0);
        else
            if isfield(F.em, 'R_hd')
                F.em = rmfield(F.em, 'R_hd');
            end
            s.zm = [];
            F = p3n_flyer_step(F, s);
            F.s.hd.t = F.s.hd.t + dt;               % its clock "time since the last heading" runs on
        end
end
end
