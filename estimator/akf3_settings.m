function s = akf3_settings(name, a, em)
%AKF3_SETTINGS Stage S5, ticket T-A: the settings struct of AKF3_INIT for a competitor name, as WPN_SIMULATE builds it for the 2D
%   members (wpn_simulate.m:3131-3151) with the baro group of the 3D filter added.
%   s = AKF3_SETTINGS(name, a, em): name 'iaer' | 'iaert' | 'vb' | 'vbt' (the suffix t = the source's epoch settings read as the
%   same memory in seconds), a = AKF_PARAMS (optionally scaled by AKF_MEMORY), em = the flyer's model (dt, gnss_every, baro_every).
%     epochs reading:  N = a.iae_N epochs for every group, rho = a.vb_rho for every group
%     seconds reading: N_am = round(a.iae_T / dt), N_b = round(a.iae_T / (baro_every dt)), N_g = round(a.iae_T / (gnss_every dt));
%                      rho of a group = a.vb_rho ^ (its step / a.vb_dt_src)
%   Only the settings of AKF_PARAMS are used (no new setting). IAE-Q is not part of the S5 flyers.
mode = regexprep(name, 't$', '');
if ~any(strcmp(name, {'iaer', 'iaert', 'vb', 'vbt'}))
    error('akf3_settings:name', 'unknown competitor "%s" (iaer, iaert, vb, vbt)', name);
end
s = struct('mode', mode, 'N_am', a.iae_N, 'N_b', a.iae_N, 'N_g', a.iae_N, 'rho_am', a.vb_rho, 'rho_b', a.vb_rho, ...
    'rho_g', a.vb_rho, 'n_iter', a.vb_n_iter, 'alpha0', a.vb_alpha0);
if name(end) == 't'
    dt = em.dt;
    sb = em.baro_every*dt;
    sg = em.gnss_every*dt;
    s.N_am = round(a.iae_T/dt);
    s.N_b = round(a.iae_T/sb);
    s.N_g = round(a.iae_T/sg);
    s.rho_am = a.vb_rho^(dt/a.vb_dt_src);
    s.rho_b = a.vb_rho^(sb/a.vb_dt_src);
    s.rho_g = a.vb_rho^(sg/a.vb_dt_src);
end
end
