function F = e3o_step(F, sens, orc)
%E3O_STEP The oracle block of one filter step (stage C0, ticket C0-1; C0_criteria.md Section 2). ORACLE: the only place a flyer reads the
%   truth, and only through the argument orc (P3N_ORC, built by the flight loop from the truth state; never through fc).
%   F = E3O_STEP(F, sens, orc): F the flyer AFTER its regular step (E3X_STEP and the E2 post block), sens the step's sensor sample, orc
%   [] before the final-pass entry, else the struct of P3N_ORC.
%   O-init: at the FIRST step at or after the final-pass entry whose GNSS epoch has no fix (sens.k a multiple of the fix interval,
%   sens.zg empty), E3O_WRITE_STATE writes the full state into the filter, once; nothing is read after.
%   O-full: from that step on, at EVERY step E3O_WRITE_WIND overwrites the wind slots with the truth wind of the step (the future wind).
%   Before the entry (orc empty) the flyer is the e2cm flyer, step for step.
if isempty(orc)
    return;
end
o = F.o;
if ~o.done
    if mod(sens.k, F.em.gnss_every) ~= 0 || ~isempty(sens.zg)
        return;
    end
    [F, rep] = e3o_write_state(F, orc);
    o = F.o;
    o.done = true;
    o.n_read = o.n_read + 1;
    o.t_read = sens.t;
    o.k_read = sens.k;
    o.e_read = rep.e;
    o.w_read = rep.w;
    o.wlp_read = orc.wlp;
    o.wt_read = rep.wt;
    if isfield(o.par, 'r_drag')             % C0_criteria.md Section 9: the drag measurement is not used in the outage
        F.em.R_acc0 = o.par.r_drag*ones(size(F.em.R_acc0));
        F.em.R_acc = o.par.r_drag*ones(size(F.em.R_acc));
    end
    if isfield(o.par, 'w_scale')            % Section 9: a faster wind than the flight's own law
        F.em.sig_h = F.em.sig_h*o.par.w_scale;
        F.em.q_wbar = F.em.q_wbar*o.par.w_scale;
    end
end
if o.wfull
    [F, rep] = e3o_write_wind(F, orc.w, o.par.p_wind);
    o.n_future = o.n_future + 1;
    o.ew_pre_max = max(o.ew_pre_max, rep.e_pre);
    o.ew_post_max = max(o.ew_post_max, rep.e_post);
end
F.o = o;
end
