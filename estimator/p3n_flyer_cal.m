function F = p3n_flyer_cal(F, op, t)
%P3N_FLYER_CAL The calibration window of a flyer's E2 post block, set by the mission (ticket T-Q; wpn_simulate.m:2098-2132).
%   F = P3N_FLYER_CAL(F, 'open', t_l): the window opens at t_l [s] (no end yet), its data buffers are cleared and the fit may run
%   again; F = P3N_FLYER_CAL(F, 'close', t_w): the window ends at t_w, the fit runs at the first step at or after t_w
%   (E3G_POST). A flyer without a post block is returned unchanged.
if isempty(F.post)
    return;
end
switch op
    case 'open'
        F.post.g.cal_post = [t, Inf];
        F.post.Uc = zeros(3, 0);
        F.post.Rc = zeros(3, 3, 0);
        F.post.Ac = zeros(2, 0);
        F.post.Wc = zeros(2, 0);
        F.post.Tc = zeros(1, 0);
        F.post.cal_pd = false;
    case 'close'
        F.post.g.cal_post(2) = t;
    otherwise
        error('p3n_flyer_cal:op', 'unknown operation "%s"', op);
end
end
