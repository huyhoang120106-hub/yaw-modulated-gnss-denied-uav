function o = wpn_e0_std(o, c, n)
%WPN_E0_STD E0-std, the estimator frozen in stage 1c (analysis/staged/stage1c.md; git tag e0-std).
%   o = WPN_E0_STD(o, c, n) adds to the WPN_SIMULATE options o, with c = SK8_PX4_PARAMS(p) and
%   n = WPN_PARAMS(p): the step 0 fix (n.esc.cal_sweep take-off sweep cycles, k_d held as
%   consider states n.esc.e0_consider) and configuration C1 = the stage 1 E0 plus F2 (Schmidt
%   consider states for the accelerometer and gyro x / y scale and cross-axis, prior
%   c.e0x.sa_sigma, c.e0x.sg_sigma). F1 is dropped: the coloured accelerometer-model states of
%   the 33-state step are inert (std 0). Chosen by the stage 1c rule (lower tilt NEES/dof on set
%   A: C1 4.48 against C0 6.47; confirmed on set B: 9.96 against 14.21). T1.1 fails for it.
%   LIMITATION (code review 2026-12-02): this shared base of every flyer (ours and all competitors) stays
%   over-confident in tilt (NEES/dof 4.5-10); after a loss a tilt error drives the velocity (g x tilt), so every
%   honesty number (rho, own-bound danger) partly reflects it for all methods alike. Its tilt / gyro-bias process
%   model is to be checked against the truth before any honesty claim (analysis/staged/env/KS_debug.md).
o.cal_sweep = n.esc.cal_sweep;
o.e0_consider = n.esc.e0_consider;
o.e0_aug = c.e0x;
o.e0_aug.ea_sigma = [0; 0];        % F1 dropped (stage 1c)
end
