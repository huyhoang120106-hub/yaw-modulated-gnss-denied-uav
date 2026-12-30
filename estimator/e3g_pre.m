function [E, em] = e3g_pre(E, acc, em)
%E3G_PRE Noise awareness of e3x (stage S5, ticket T-P; S5_design.md Section 7 P): E1G_PRE for the 3D filter.
%   [E, em] = E3G_PRE(E, acc, em): acc is the 3 x 1 body accelerometer sample. E1G_PRE is called unchanged on
%   acc(1:2) with E.oc.Ram = diag([em.R_acc0; em.R_head]) (the fixed tuning) and the result is written back as the
%   per-axis accelerometer variance em.R_acc = diag(ob.Ram(1:2, 1:2)) (2 x 1). With E.g.noise_adapt false it is
%   em.R_acc0. The z accelerometer is not a measurement of e3x (it drives the vertical channel), so no z variance
%   is estimated or adapted; the z vibration's effect on the vertical process noise is reported, not adapted.
%   E fields as E1G_PRE: g (a_n, s_nom2, noise_adapt), dn, ap; oc is set here. Sensor samples only.
E.oc.Ram = diag([em.R_acc0(:); em.R_head]);
[E, ob] = e1g_pre(E, acc(1:2));
em.R_acc = diag(ob.Ram(1:2, 1:2));
end
