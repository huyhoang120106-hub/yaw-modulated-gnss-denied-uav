function D = obsp_dtcheck()
%OBSP_DTCHECK Stage OBS-P checks V4 / V4b: median radius at 300 s after the loss for dry05, wind
%   direction 0, t_loss 360 s, primary wind-rate std, with a fresh linearisation at b.dt and b.dt / 2.
%   D.m300 (1 x 2), D.rel = relative change with dt halved.
[b0, p, g] = obsp_params();
[~, r_w] = mil_low_altitude(p.wind.altitude, p.wind.mil);
c = g.cells(strcmp({g.cells.name}, 'dry05'));
wv = [c.w; 0; 0];
Va = max(norm(b0.V*[1; 0; 0] - wv), p.wind.V_min);
cs = struct('tr_fun', @obsk_traj, 'T_exc', g.T_exc, 'exc', 'none');
dts = [b0.dt, b0.dt/2];
D.m300 = NaN(1, 2);
for id = 1:2
    b = b0;
    b.dt = dts(id);
    b.gnss_every = round(1/(p.gnss.rate*b.dt));
    b.uplink_every = round(1/b.dt);
    b.t_loss = 360;
    b.w_mean = wv;
    b.gust_sigma = [c.sigma; c.sigma; c.sigma*r_w];
    b.gust_tau = [g.L; g.L; p.wind.altitude]/Va;
    m = bnd_model_params(p, b);
    nom = bnd_nominal(p, b, cs, m);
    lin = bnd_linearize(nom, m, b);
    r = bnd_pcrb(lin, nom, b, bnd_opt(b, 'dwdt', g.dwdt_primary, 'keep_wd', true, 'mag_cal', true));
    D.m300(id) = obsp_medr(r.P_ph(:, :, r.k_loss + round(300/b.dt)));
end
D.rel = (D.m300(2) - D.m300(1))/D.m300(1);
end
