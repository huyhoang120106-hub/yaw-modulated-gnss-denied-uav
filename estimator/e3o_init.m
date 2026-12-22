function o = e3o_init(oc)
%E3O_INIT The oracle block of an oracle flyer (stage C0, ticket C0-1; analysis/staged/env/C0_criteria.md Section 2): its settings and its log.
%   o = E3O_INIT(oc): oc = fc.oracle of P3N_FLYERS (settings only: wfull, T_lp, the floors p_pos, p_vel, p_att, p_ba, p_bg, p_wind,
%   p_kd). o.par = the settings; o.wfull; o.done (the one truth read has happened); the log: n_read (reads of the state: 1 once done),
%   t_read, k_read (the read step), n_future (steps with the future wind written: 0 for O-init), e_read (3 x 1: position m, velocity m/s,
%   attitude rad errors of the filter just after the read), w_read, wlp_read (3 x 1: the wind slots written at the read and the
%   truth low-pass; wt_read the truth total they must equal: the low-pass, or the wind of the instant with gust_now), ew_pre_max, ew_post_max (O-full: the largest filter wind error to the truth before / after
%   the write of a step, m/s). ORACLE: this block exists only in the flyers of kind 'e3o'; it holds no truth.
o.par = oc;
o.wfull = logical(oc.wfull);
o.done = false;
o.n_read = 0;
o.t_read = NaN;
o.k_read = NaN;
o.n_future = 0;
o.e_read = NaN(3, 1);
o.w_read = NaN(3, 1);
o.wlp_read = NaN(3, 1);
o.wt_read = NaN(3, 1);
o.ew_pre_max = 0;
o.ew_post_max = 0;
end
