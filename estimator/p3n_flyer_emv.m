function v = p3n_flyer_emv(em, P)
%P3N_FLYER_EMV The values of a flyer's filter that the S5 log reads (S5_criteria.md Section 5 item 3, checks C3 and V): the gust
%   and mean-wind settings sig_h, tau_h, q_wbar (the horizontal law E2 writes), the vertical slots sig_v, tau_v, q_wz and the
%   prior-propagated variance P39 = P(39, 39) of the vertical mean-wind state. v = P3N_FLYER_EMV(em, P): em the flyer's model
%   (E3X_MODEL), P its error covariance ([] gives P39 NaN). em empty (a flyer without these settings, kind e3p): every value NaN.
%   Sensor-side values only; no truth.
v = struct('sig_h', NaN, 'tau_h', NaN, 'q_wbar', NaN, 'sig_v', NaN, 'tau_v', NaN, 'q_wz', NaN, 'P39', NaN);
if isempty(em)
    return;
end
v.sig_h = em.sig_h;
v.tau_h = em.tau_h;
v.q_wbar = em.q_wbar;
v.sig_v = em.sig_v;
v.tau_v = em.tau_v;
v.q_wz = em.q_wz;
if ~isempty(P)
    v.P39 = P(em.ix.wz, em.ix.wz);
end
end
