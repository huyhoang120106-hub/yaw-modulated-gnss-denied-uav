function e = bnd_eval(lin, nom, b, c)
%BND_EVAL Posterior CRB variants, Gramian and feasibility of one WP1 case.
%   e = BND_EVAL(lin, nom, b, c), c from BND_CASES. Variants of the wind rate:
%   dw/dt in b.dwdt at tau_wd = b.tau_wd, and dw/dt = b.dwdt_decision at
%   tau_wd in b.tau_wd_sens. For each (BND_SUMMARY): tilt principal std at
%   t_loss and t_loss + T for T in b.T_drift, along/cross-wind std, implied
%   drift, position PCRB. The Gramian (BND_GRAMIAN) uses the decision options.
%   e.series: time after t_loss, larger principal tilt std and horizontal
%   position RMS std of the decision variant. Closed-loop cases keep the error
%   map at the end time of E (e.M_end, e.P_loss, e.k_end) for BND_OUTBACK.
opt0 = bnd_opt(b, c.opt{:});
opt0.closed_loop = c.closed_loop;
e.name = c.name;
e.case = c;
e.feas = nom.feas;
e.cost = nom.cost;
e.trim_res = nom.trim_res;
e.var = struct('dwdt', {}, 'tau_wd', {}, 's', {});
for dw = b.dwdt
    o = opt0;
    o.dwdt = dw;
    o.closed_loop = c.closed_loop && dw == b.dwdt_decision;
    r = bnd_pcrb(lin, nom, b, o);
    e.var(end+1) = struct('dwdt', dw, 'tau_wd', o.tau_wd, 's', bnd_summary(r, nom, b));
    if dw == b.dwdt_decision
        k = r.k_loss:numel(r.t);
        e.series.t = r.t(k) - b.t_loss;
        e.series.tilt_max = zeros(1, numel(k));
        for i = 1:numel(k)
            e.series.tilt_max(i) = sqrt(max(eig(r.P_tilt(:, :, k(i)))));
        end
        e.series.pos = sqrt(squeeze(r.P_ph(1, 1, k) + r.P_ph(2, 2, k))).';
        if o.closed_loop
            e.k_end = r.k_loss + round(bnd_outback_time(b)/b.dt);
            e.M_end = r.M(:, :, e.k_end);
            e.P_loss = r.P_loss;
        end
    end
end
for tw = b.tau_wd_sens
    o = opt0;
    o.dwdt = b.dwdt_decision;
    o.tau_wd = tw;
    o.closed_loop = false;
    r = bnd_pcrb(lin, nom, b, o);
    e.var(end+1) = struct('dwdt', o.dwdt, 'tau_wd', tw, 's', bnd_summary(r, nom, b));
end
og = opt0;
og.closed_loop = false;
e.G = rmfield(bnd_gramian(lin, nom, b, og), {'W'});
end
