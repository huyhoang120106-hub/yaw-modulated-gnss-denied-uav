function w = p3n_wlaw(key)
%P3N_WLAW Constant horizontal wind laws given to the rivals and to E2's own twin (run fc; analysis/staged/env/FC_criteria.md Section 2).
%   w = P3N_WLAW(key): a struct with some of sig [m/s], T [s], q [m/s/sqrt(s)]; P3N_FLYER_MAKE writes the given ones into em.sig_h, em.tau_h, em.q_wbar at the build and
%   nothing changes them in the flight. A field that is absent keeps the E0 value. The vertical slots (sig_v, tau_v) keep their E0 values, as under E2's own law (E3G_POST).
%     'q05'   the mean-wind random walk of the user's decision of 2026-12-04 (decisions.md), sigma and T as before
%     'q10'   the best constant of the 2D stages RC and S3, sigma and T as before
%     'med'   the median of the laws E2 v5 identified on the S7 calibration segments
%     'pool'  the one law whose structure function fits the mean of those laws' structure functions
w = struct();                       % [-] NUMERIC: no field = the E0 value stays
switch key
    case 'q05'
        w.q = 0.05;                 % [m/s/sqrt(s)] SOURCE: PX4 EKF2_WIND_NSD default 0.05 (module.yaml:275); decisions.md 2026-12-04
    case 'q10'
        w.q = 0.1;                  % [m/s/sqrt(s)] SOURCE: analysis/staged/env/RC.md, S3.md: E1h with q x 10, the best constant in 2D
    case 'med'
        w.sig = 0.6458;             % [m/s] SOURCE: computed, experiments/ml/s7_const_law.py from S7_e2_laws.csv (597 calibration flights)
        w.T = 7.206;                % [s] SOURCE: as above
        w.q = 0.03418;              % [m/s/sqrt(s)] SOURCE: as above
    case 'pool'
        w.sig = 0.7495;             % [m/s] SOURCE: computed, experiments/ml/s7_const_law.py from S7_e2_laws.csv (597 calibration flights)
        w.T = 7.4598;               % [s] SOURCE: as above
        w.q = 0.05831;              % [m/s/sqrt(s)] SOURCE: as above
    otherwise
        error('p3n_wlaw:key', 'unknown constant wind law "%s" (q05 | q10 | med | pool)', key);
end
end
