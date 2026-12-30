function em = e5x_kd_free(em, sig0)
%E5X_KD_FREE Rival "Crocoll" on the strapdown base (user 2026-12-24, "Them Crocoll"; analysis/staged/env/CRC_criteria.md): the body x, y drag coefficients are ordinary
%   constant states of the filter, estimated with every measurement from take-off on, with and without GNSS (Crocoll, diss. KIT 2015, eq. 6.84 and 6.87: k_f' = 0).
%   em = E5X_KD_FREE(em, sig0): the two drag-scale states (em.ix.kd(1:2), the factors on em.dm, so on k_fx and k_fy) leave the consider list em.ix.consider, which is the
%   only thing that keeps E5X_STEP from updating them, and their prior variance em.P0 becomes sig0^2 (relative 1 sigma). No process noise (E5X_STEP adds none), no bound (the
%   source's internal method states none). The z scale and the accelerometer / gyro consider states stay as they are. Needs em.kd_meas 'schmidt': with 'inflate' the filter
%   never sees the drag columns. Called once, by P3N_FLYER_MAKE, before the filter is initialised.
if ~strcmp(em.kd_meas, 'schmidt')
    error('e5x_kd_free:kd_meas', 'learning the drag scale needs em.kd_meas = ''schmidt'', not "%s"', em.kd_meas);
end
ik = em.ix.kd(1:2);
if ~all(ismember(ik, em.ix.consider))
    error('e5x_kd_free:twice', 'the drag scale is already estimated');
end
em.ix.consider = setdiff(em.ix.consider, ik, 'stable');
em.P0(ik, ik) = sig0^2*eye(2);
end
