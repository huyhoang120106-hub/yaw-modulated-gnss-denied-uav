function D = obsk_dtcheck()
%OBSK_DTCHECK Stage OBS-K check V4: s_k (OBSK_SUMMARY) of S0 and S1 at the primary setting (wind
%   direction 0, sigma_u 0.5, g.t_loss_primary, g.dwdt_primary) with the grid step b.dt and b.dt / 2.
%   D.sk (2 x 2: rows S0, S1; columns dt, dt / 2), D.rel = relative change (dt / 2 against dt).
[b0, p, g] = obsk_params();
I = bnd_index();
[~, r_w] = mil_low_altitude(p.wind.altitude, p.wind.mil);
s = 0.5;
wv = [g.w_speed; 0; 0];
Va = max(norm(b0.V*[1; 0; 0] - wv), p.wind.V_min);
names = {'none', 'yaw'};
dts = [b0.dt, b0.dt/2];
D.sk = NaN(2, 2);
for ic = 1:2
    for id = 1:2
        b = b0;
        b.dt = dts(id);
        b.gnss_every = round(1/(p.gnss.rate*b.dt));
        b.uplink_every = round(1/b.dt);
        b.t_loss = g.t_loss_primary;
        b.w_mean = wv;
        b.gust_sigma = [s; s; s*r_w];
        b.gust_tau = [g.L; g.L; p.wind.altitude]/Va;
        m = bnd_model_params(p, b);
        cs = struct('tr_fun', @obsk_traj, 'T_exc', g.T_exc, 'exc', names{ic}, 'amp', g.sweep_amp, ...
            'rate', g.sweep_rate, 'dV', g.speed_dV, 'T', g.speed_T, 'ramp', g.speed_ramp);
        nom = bnd_nominal(p, b, cs, m);
        lin = bnd_linearize(nom, m, b);
        r = bnd_pcrb(lin, nom, b, bnd_opt(b, 'dwdt', g.dwdt_primary));
        P = r.P_loss(I.e.kd(1:2), I.e.kd(1:2));
        D.sk(ic, id) = 0.5*sqrt(sum(P(:)));
    end
end
D.rel = (D.sk(:, 2) - D.sk(:, 1))./D.sk(:, 1);
end
